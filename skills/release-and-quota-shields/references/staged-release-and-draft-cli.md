# 受控双环境发布与非技术协作者草稿投喂细则

## 1. GitHub Actions 双环境流水线要点

### `deploy-staging.yml`（合入 `staging` 自动触发）

1. **离线门禁 Job**：`frozen-lockfile` 安装依赖 → 本地空白库跑全量 SQL 迁移校验 → `typecheck`（0 报错）→ 离线测试 + 100% 覆盖率门禁 + 架构守卫。
2. **预发部署与真网冒烟 Job**（依赖上一 Job 成功）：
   - 校验目标配置指向 `staging` 预发数据库（防误连生产库）；
   - 应用远端预发数据库增量迁移；
   - 构建预发产物、上传隐藏 Source Maps 并删除 `dist/**/*.map`；
   - 部署至预发环境；
   - **真网 HTTP E2E 冒烟**：用真实 HTTP 请求校验 `/api/v1/health`、首页与核心静态 CSS/JS 可达性、以及受保护路由的未登录拦截状态码。

### `deploy-production.yml`（仅限 `workflow_dispatch` 手动触发）

- 禁止配置 `on: push`；必须在工作流首步硬校验 `github.ref == 'refs/heads/main'`，防止误从功能分支手动触发发往生产。
- 同样先过完整离线门禁，再执行生产库增量迁移、去除 `.map`、部署生产并跑线上健康与 E2E 冒烟检查。

---

## 2. 非技术协作者「CLI + Skill + 草稿隔离」架构契约

当团队中有不会写代码但会使用 AI 对话工具的业务协作者（如课程研发、题库编辑、文档运营）时，采用以下五步闭环既能发挥 AI 生产力，又能保证生产零事故：

```text
[协作者本机 AI CLI + 项目级 SKILL.md]
        │  1. 本地 init / validate（离线校验结构、必填项、拦截 ../ 与软链接越界）
        │  2. media/check（批量比对 SHA-256，已存在资源 100% 跳过重复上传）
        │  3. push-draft（仅限受限角色 Bearer Token，单文件体积上限 + 禁 SVG）
        ▼
[服务端独立草稿表 content_drafts（status = 'pending'）]
        │  • 线上普通用户完全不可见，线上旧版本与媒体授权表零改动
        │  • 返回 ?preview=draft 试玩链接（仅管理员角色可读，且试玩不写正式学习/业务进度）
        ▼
[总管理后台 — 超级管理员两步确认点击「正式上架」]
        │  • CAS 乐观锁（expectedRevision）+ payload_sha256 完整性写正式快照表
        │  • 正式资源归属锚定在平台超管名下（离职禁用原编辑账号不影响线上已发内容）
        ▼
[线上全量用户立即可见]
```

### 配套项目级 Skill 的写法要点

在业务仓库 `.agents/skills/<领域>-authoring/SKILL.md` 中给协作者的 AI 写清楚：

1. 先跑 `whoami` 检查登录态，未登录时引导协作者在终端手动执行一次 `login`（密码输入不回显，AI 全程不索要、不接触密码与云密钥）；
2. 推送前必跑本地离线 `validate`，修完所有结构或缺失资源错误再执行 `push-draft`；
3. 推送成功后输出草稿版本号、试玩预览链接，并提醒通知超级管理员在后台确认上架。
