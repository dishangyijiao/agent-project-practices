---
name: release-and-quota-shields
description: 双环境受控发布流、非技术角色草稿物理隔离投喂、全栈可观测性与云免费额度/按量计费防盗刷护盾。当配置 GitHub Actions Staging/Production 发布、接入 Sentry Source Maps、为教研/运营设计安全内容提交 CLI 与 Skill、或加固 Cloudflare Workers/D1/R2 及云服务的防穿透限流策略时触发。
---

# 双环境受控发布、草稿安全投喂与零账单防盗刷护盾

## 1. Staging / Production 双环境受控发布流

严禁直接向 `main` 推送代码或设置 `push main` 自动部署生产环境。标准三环境闭环：

| 环境 | 分支 | 数据库与存储策略 | 触发与验真方式 |
| --- | --- | --- | --- |
| **Local** | 功能分支 / `demo/*` | 本地内存或本地模拟库，一键种子脚本灌入测试账号 | 本地跑 `typecheck` + `100%` 覆盖率门禁 + `build` |
| **Staging** | `staging` | **独立预发数据库**（与生产物理隔离）；大型只读静态资源桶可按需只读共享以节省容量 | PR 合入 `staging` **自动执行**：门禁检查 → 预发库迁移 → 部署预发服务 → **真实 HTTP 线上 E2E 冒烟检查** |
| **Production** | `main` | 生产数据库与生产存储（部署前校验目标配置名称防串环境） | Staging 验收满意 → **人工合并** `staging → main` PR → **人工手动触发** `workflow_dispatch` 生产部署 → 线上健康检查与冒烟 |

详细发布规程与回滚预案见 [受控发布与草稿隔离投喂](references/staged-release-and-draft-cli.md)。

## 2. 非技术协作者的「零云密钥 CLI + 草稿物理表隔离」范式

当教研、编辑或运营人员也使用 AI CLI（如 Codex、Claude、豆包、Kimi）批量生产内容包并希望便捷提交到平台时：

1. **零云密钥下放**：严禁给非技术协作者分发云厂商 API Token、数据库连接串或 `wrangler --remote` 权限；仅在后台为其开通受限业务角色（如 `content_editor`），通过薄 CLI 登录换取可随时吊销的会话 Bearer Token（存入本机 `~/.config/<app>/cli.json`，权限 `0600`，终端交互输入密码掩码隐藏，支持 `logout` 主动吊销）。
2. **物理禁删与草稿表物理隔离**：
   - 受限角色接口（如 `/api/v1/authoring/*`）只提供读取列表、去重上传媒体与保存「待上架草稿」，**物理不提供任何删除接口或直发正式接口**；
   - 未发布草稿必须存储在**独立的草稿表**中，在超级管理员点击上架前**零写入线上正式快照表与媒体授权表**（防止老内容提前泄露新草稿、防止普通用户凭哈希枚举未审核草稿媒体）；
   - 超级管理员在总后台二次确认点击上架时，将正式版本归属锚定在平台管理员名下（防止未来禁用离职编辑账号导致线上已发布内容失效）。
3. **CLI 本地防穿越**：CLI 解析本地清单打包资源时，必须用 `realpath` 校验所有引用文件均位于内容包根目录之内，拦截 `../` 与软链接越界读取本机敏感文件，并禁止上传 `.svg` 等可执行脚本载体（媒体响应头加 `Content-Security-Policy: default-src 'none'; sandbox`）。

## 3. 可观测性与隐私默认安全（Sentry 全栈规范）

1. **默认零个人隐私（Zero-PII）**：前后端统一显式设置 `sendDefaultPii: false`；前端错误回放仅开启报错采样（`replaysSessionSampleRate: 0`、`replaysOnErrorSampleRate: 1.0`），并强制开启全文字与媒体遮罩（`maskAllText: true, blockAllMedia: true`）。
2. **隐藏 Source Maps 自动上传与清理**：构建开启 `sourcemap: "hidden"`，CI 部署时自动注入 Debug ID、上传至 Sentry，并在打包发布到静态CDN前**彻底删除产物目录中的 `*.map` 文件**（线上既能精准还原 TypeScript 源码行号，又不向公网暴露源码）。
3. **客户端上报风暴熔断**：前端 `VITE_SENTRY_DSN` 暴露在浏览器端，必须在 `beforeSend` 中内置单页生命周期上报上限（如最多 `10` 条），超出直接返回 `null` 丢弃，防止单个页面死循环在几十秒内刷穿每月免费配额。

## 4. 云免费额度 / 按量计费服务的「零账单防盗刷护盾」

针对 Serverless（如 Cloudflare Workers + D1 + R2）或按请求/按操作数计费的云存储服务，落地 5 层防盗刷机制（详见 [可观测性与防盗刷实现细则](references/observability-and-quota-shields.md)）：

1. **关闭存储桶公网直连 + 静态路由白名单分流**：禁用公网直连桶域名，所有流量经网关鉴权或边缘缓存；将构建静态资源交给免费无限额度的边缘静态托管，仅对明确的业务路径运行动态 Worker。
2. **边缘缓存剥离 `?query` 穿透参数 + `404` 短缓存护盾**：公开静态路径（如 `/public/*`）生成边缘缓存键时统一清空 `url.search`（阻断 `?bust=随机数` 缓存穿透），对不存在路径的 `404` 设置 `public, max-age=60` 纳入边缘缓存，并对无文件后缀或超长路径前置直接返回 `404`（`0` 次对象存储调用）。
3. **内容寻址媒体单次读取与 `ETag 304` 零存储短路**：普通 `200 GET` 直接单次 `get()`（杜绝先 `head()` 再 `get()` 双倍计费）；鉴权通过后若 `If-None-Match` 命中内容哈希直接返回 `304`（`0` 次存储调用），并设置 `max-age=31536000, immutable`。
4. **有界内存 + 零写库的登录防爆破限流**：仅信任不可伪造的边缘真实 IP（如 `CF-Connecting-IP`，绝不读 `X-Forwarded-For`），采用 `(ip, email)` 与 `(ip)` 双层有界内存滑动窗口，前置拒绝超大请求体（`> 2 KB` → `413`）与超长密码（`> 128` 字符），失败与 `429` 全程 **0 次数据库写入**。
5. **公开端点免会话查库**：健康检查与登录提交等公开路由跳过前置会话查库，并拒绝超长伪造 Token，阻断携带垃圾凭证刷数据库读配额。
