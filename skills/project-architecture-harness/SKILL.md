---
name: project-architecture-harness
description: 软件项目开局架构设计与存量项目重构护栏。当需要从 0 到 1 搭建新项目、重构老项目目录分层、编写 AGENTS.md 总纲、设置 100% Design Token 与单文件行数内聚门禁、或规划双轨开发分支与仓内防熵增清理时触发。
---

# 软件项目架构分层与防熵增护栏

用于指导新项目初始化（Greenfield）或存量项目架构治理（Brownfield Retrofit），将软性的架构口头约定转化为可由测试和 CI 自动执行的硬边界。

## 1. 动工前先对齐的 4 个架构决策

遇到模糊需求或重构任务时，不要直接写业务代码，先核清或用单选题与项目负责人确认：

1. **仓库形态**：单仓全栈（`shared/` + `frontend/` + `backend/`）还是多仓分离（`frontend` / `backend` / `infra` / `assets` 独立媒体仓）。
2. **部署与可移植边界**：云原生 Serverless、容器自托管（Docker / K8s），还是需保持「零云厂商锁定」（云绑定收口至薄适配层）。
3. **角色与多租户隔离主键**：请求鉴权边界、租户/家庭/产品隔离字段（如 `tenant_id` / `owner_id`）及敏感隐私红线（禁止落库的 PII）。
4. **协作轨道**：是否需要开启「原型探索轨（`demo/*`）vs 正式工程轨（`feat/*`）」或「确定性功能轨 vs AI 提示词评测轨」。

## 2. 六条核心架构铁律

### 2.1 单一真源 `AGENTS.md`（`<= 200` 行）+ 命名陷阱表

- 仓库根目录只维护一份 `AGENTS.md` 作为全 CLI 唯一真源；为兼容只读 `CLAUDE.md` 的旧工具，根目录 `CLAUDE.md` 仅写一行 `@AGENTS.md`（或由 CI 禁建双份正文）。
- `AGENTS.md` 硬上限 **`<= 200` 行**，只放：项目定位与文档路由表（为长参考文档标注预估 Token 体量，引导 Agent 按标题 `rg` 检索而非整篇吞入）、协作轨道、目录边界表、安全/覆盖率红线、常用门禁命令，以及 **命名与业务陷阱表（Naming Traps）**。
- 可直接基于 [AGENTS.md 模板](templates/AGENTS.md.tmpl) 与 [中文文案规范模板](templates/writing-style.md.tmpl) 裁剪落地。

### 2.2 单向无环依赖（DAG）与零厂商锁定分层

- 顶层职责单向依赖，严禁反向引用或跨层循环依赖：
  - `shared/`：纯领域规则、状态机、协议校验、哈希与目录常量（**零 DOM、零 IO、零前后端框架与云厂商 SDK**）。
  - `frontend/`：纯视图与交互状态，只依赖 `shared/`；面向中文用户的界面零未翻译英文状态词泄露。
  - `backend/routes/`：薄 HTTP 路由编排（鉴权、同源校验、`Cache-Control: private, no-store`），**严禁写裸 SQL / ORM 查询或重业务逻辑**。
  - `backend/domains/`：纵向业务域服务，通过依赖注入接收 `db`、`storage`、`now` 时钟，**100% 可离线单测**。
  - `backend/adapters/` & `entrypoints/`：屏蔽具体数据库、对象存储、边缘缓存与云运行时差异（运行时入口文件硬上限 `< 200` 行）。
- 详细分层细则、存量棘轮与后端静态安全守卫见 [分层与内聚细则](references/layering-and-cohesion.md)（约 `1,900 tokens`）。

### 2.3 UI 100% Design Token 硬门禁（跨 Web / 移动端）

- 所有颜色、字号、间距、圆角、阴影集中定义在统一 Token 文件（Web `tokens.css`、Apple SwiftUI `DesignTokens.swift`、Android Compose `DesignTokens.kt` 等）。
- 除 Token 定义文件外，业务组件与样式文件中**严禁硬编码裸 Hex 颜色（`#xxx`）、裸 `rgb()` 或非 `1px/1.5px` 细线的随意裸像素/字号尺寸**。

### 2.4 模块内聚、存量项目棘轮（Ratchet）与静态安全守卫

- **新项目（Greenfield）**：业务与 UI 单文件目标 **`<= 250` 行**、硬上限 **`<= 300` 行**，全仓执行零债务与 `100%` 覆盖率门禁。
- **存量老项目（Brownfield Ratchet）**：将既有历史债务（超长巨石文件、历史 `# pragma: no cover`、视图层直调 ORM）冻结为版本化 JSON 基线文件——**只允许减少、绝不允许新增**，同时对本次改动行强制执行 `Diff 100%` 覆盖率棘轮。
- **后端生产级静态安全守卫**：接入日志 PII 静态扫描、危险运维命令默认 `--dry-run`、迁移只追加禁改历史、前后端共享契约防漂移、新增接口必配鉴权测试与批处理/重试上限检查（详见 [分层与内聚细则](references/layering-and-cohesion.md)）。

### 2.5 双轨隔离与仓内零过程文件

- 区分快速探索与严肃主干、区分确定性代码与概率性 Prompt 调优；仓库内不留一次性计划文档、临时诊断 workflow 或废弃迁移脚本。
- 详细分支、`git worktree` 多代理隔离与清理规程见 [双轨协作与工作区卫生](references/dual-track-and-hygiene.md)（约 `1,600 tokens`）。

### 2.6 把规则写进自动化架构守卫测试

- 规则写完后，同步在测试目录落地架构守卫单测（参考 [架构守卫测试模板](templates/architecture-guards.test.mjs.tmpl)），每次跑单测与 CI 自动扫描：
  1. `AGENTS.md` 行数 `<= 200` 且无双份冲突规则文件；
  2. `shared`、`frontend`、`backend` import 方向无环且无越界依赖；
  3. 前端源码零裸 Hex 色值与死链；
  4. 全仓业务源码单文件行数未越过硬上限；
  5. **防削弱契约守卫（Anti-Reward-Hacking）**：全仓零 `@ts-ignore`、`@ts-expect-error`、`c8 ignore`、`v8 ignore`、`node:coverage disable`、`test.skip` 与 `{ skip: true }`。
