# 四层正交验真测试设计手册

## 1. 黄金语料回放（Golden Corpus）与跨模块真实 SQLite 联调

### 常见同源盲区

- 模块 A 负责「发布快照」，单测里只断言了写入的 JSON 结构符合模块 A 自己的预期；
- 模块 B 负责「读取快照」，要求顶层必须有 `version: "xxx@1"` 协议号，否则直接抛异常；
- 两个模块各自单测覆盖率都是 100%，合到线上立刻崩溃。

### 标准测法

1. **真实 SQLite 迁移建库**：在内存 SQLite（如 Node `node:sqlite` `DatabaseSync(":memory:")`）中按顺序执行仓库 `migrations/*.sql` 的真实 DDL，而不是手写假 `db.prepare` 桩（真实 SQLite 能当场抓出列名拼写错误、`CHECK` 约束失败与 `NOT NULL` 违例）。
2. **写读跨模块闭环**：用模块 A 写入数据后，**直接调用模块 B 和模块 C 的真实查询入口**验证列表可见性、权限隔离和版本排序（例如验证 `@24` 排在 `@9` 前面，避免字符串字典序把 `@9` 排在 `@24` 前面）。
3. **历史样本全量回放**：从真实历史包或旧版导出器产出的多样化样本中提取脱敏语料集，断言 `checked === passed` 且数量大于 0。
4. **纯逻辑 `requires / ensures` 随机属性不变量与参考规格差分测试**：
   - 手写单测只能覆盖作者想到的几组固定数值（常漏掉负数、`NaN`、空集、重复元素与时钟乱序组合）。
   - 对 `shared/` 中的调度、排序、配额、限流等纯函数，使用固定种子伪随机数生成器（确定性可复现，零外部库依赖）生成 `1,000` 组随机合法/畸形输入，验证后置契约 `ensures` 恒成立，或与几十行极简慢速参考模型（Reference Spec）做差分对账：

```js
// 确定性种子 PRNG（Mulberry32），失败时 100% 可复现
function createSeededRng(seed = 0x5eed1234) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
```

---

## 2. 底层资源调用计数探针（Resource-Call Spy Invariant）

验证性能优化、缓存或防盗刷护盾时，**绝不能只测 HTTP 响应状态码和响应体**，必须断言底层昂贵资源的真实调用次数：

```js
// 示例：验证随机 Query 参数不会穿透边缘缓存打到对象存储
r2Spy.resetCounts();
for (let i = 0; i < 50; i += 1) {
  const res = await servePublicAsset(new Request(`https://example.com/public/font.woff2?bust=${i}`));
  assert.equal(res.status, 200);
}
assert.equal(r2Spy.counts.get, 1, "随机 query 参数不得穿透边缘缓存重复读取对象存储");
assert.equal(r2Spy.counts.head, 0, "普通 200 GET 不得先 head 再 get 双倍计费");
```

必测的 4 条零泄露不变量：

- 重复 `200` / `404` 静态请求（含随机 `?query`）→ 首次后 `storage.get === 0`；
- 匹配 `If-None-Match` 的 `304` 请求 → `storage.head + storage.get === 0`；
- 携带伪造超长 Cookie / Bearer 访问公开健康检查或登录接口 → `db.reads === 0`；
- 登录限流触发 `429` 或失败记录期间 → **`db.writes === 0`**（防止攻击者借错误审计日志写爆数据库每日写配额），且 `429` 拦截后 `db.reads === 0`。

---

## 3. 确定性时钟、有界内存与安全对抗矩阵

### 3.1 冻结时钟与精确边界

所有依赖时间的业务函数通过参数注入 `now = () => new Date()`：

- 限流窗口 `15` 分钟：在 `T + 14m59s` 断言 `allowed === false && retryAfterSeconds === 1`；推进 `2s` 到 `T + 15m01s` 断言 `allowed === true`。
- 严禁在单测中使用 `setTimeout` / `sleep` 等待真实挂钟时间（既拖慢测试又会在分钟整点边界随机抖动失败）。

### 3.2 限流器的两个必测对抗不变量

1. **防伪造头绕过（Header-Spoofing Invariant）**：固定可信边缘 IP 头（如 `CF-Connecting-IP: 203.0.113.9`），每次请求轮换不同的 `X-Forwarded-For: 10.0.0.${i}`，断言达到阈值后照样返回 `429`。
2. **受害者隔离（Victim-Isolation / Anti-Lockout Invariant）**：攻击者 IP `203.0.113.9` 对账号 `user@example.com` 刷到 `429` 的**同一时刻**，合法用户从 `198.51.100.7` 使用正确密码登录 `user@example.com`，断言**必须返回 `200`**（证明攻击者无法恶意锁死他人账号）。
3. **防内存溢出（Bounded-Memory Invariant）**：循环灌入 `5,000` 个不同随机 IP 与邮箱组合，每次断言 `limiter.size() <= maxEntries`。

### 3.3 角色权限全路由矩阵

对受限角色（如普通租户、内容编辑角色），不要只测一个接口返回 `403`，而要用表格驱动循环遍历**所有写接口与删除接口**（`POST` / `PUT` / `PATCH` / `DELETE`），断言非授权路径 100% 返回 `401/403/404`，不存在遗漏的旁路直写端点。

---

## 4. 异构红队自审提示词（`grill yourself` 清单）

在准备提 PR 前，对照以下 6 个问题逐条拷问当前 Diff：

1. 如果外部传入 `5 MB` 字符串、空对象、负数、非法日期（如 `2026-99-99`）或协议相对 URL（`//evil.example/x`），哪一行会抛未捕获异常或耗尽 CPU？
2. 如果两个请求在同一毫秒并发执行，会不会因为缺少 CAS 乐观锁（`expectedRevision` / `WHERE revision = ?`）互相静默覆盖？
3. 如果底层存储里的快照 JSON 被篡改，读取端是会安全拒绝（fail-closed 校验 `payload_sha256`），还是会带着脏数据静默回退（fail-open）？
4. 如果某个管理员或员工账号未来被禁用（`status = 'disabled'`），他之前审核发布过的全局公共资源会不会意外跟着全部 `404` 失效？
5. 改完之后有没有留下不再使用的死代码、超过 `300` 行的膨胀文件或未同步的文档？
6. 如果我上面某一行写错了，现有测试里哪一条断言会立刻变红？如果没有，现在立刻补上那条测试。

---

## 5. 防注水测试三件套（Anti-Hollow Tests、事故锚点与变异测试）

1. **无断言空壳测试 AST 拦截（Anti-Hollow Guard）**：
   - AI 为了凑覆盖率有时会写只调用函数、不做任何结果验证的测试（甚至只写 `assert True`）。
   - 在架构守卫中解析测试文件 AST：要求每个 `test_*` / `it(...)` 函数体内至少包含一条有效断言（`assert` / `pytest.raises` / `assert.*` / `expect(...)`），零断言或恒真断言直接红灯拦截。
2. **线上事故「不变量锚点」（Incident Invariant Anchors）**：
   - 每修完一次真实线上故障或严重回归 Bug，都在回归测试上标记规范化的事故锚点注释或元数据（例如 `# INVARIANT-ANCHOR: #1284`），并把锚点清单纳入 CI 校验：**已登记的事故锚点只许增、绝不许被后续 AI 重构误删**。
3. **高风险域变异测试（Mutation Testing）**：
   - 覆盖率只证明「代码被跑过」，不证明「断言真的看住了逻辑」。
   - 对资金结算、计费单价、权限鉴权、状态机流转等高风险纯逻辑模块，定期运行变异测试工具（Python 用 `mutmut`，JS/TS 用 `Stryker`），自动把 `>` 改为 `>=`、`and` 改为 `or`、`+ 1` 改为 `- 1`——若发生代码变异后单测依然全绿（Survived Mutant），说明现有断言存在盲区，立刻补齐边界断言。
