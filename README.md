# Agent Project Practices（Agent 驱动开发的软件项目最佳实践 Skills）

[English](./README.en.md)

沉淀自多个全栈生产项目的 **「人 + AI 编码 Agent」实战软件工程技能集（Agent Skills）**。把容易被 AI 忽略或做偏的架构边界、测试真伪、发布安全与云配额防盗刷经验，浓缩为可按需唤醒、带机械守卫模板的轻量通用 Skills。

原生兼容 **豆包 (`doubao`)、Kimi (`kimi`)、千问 (`qwen`)、Trae (`trae`)、Claude Code (`claude`)、Codex (`codex`)、Antigravity / Gemini (`agy`)、Cursor (`cursor`)**。

---

## 包含的 4 个核心技能

| 技能目录 | 触发时机 | 解决的核心工程问题 |
| --- | --- | --- |
| [`project-architecture-harness`](./skills/project-architecture-harness/SKILL.md) | 从 0 到 1 起新项目、重构存量老项目、编写 `AGENTS.md`、配置后端安全守卫或多 Agent 并行开发 | 单一真源 `AGENTS.md`（`<= 200` 行）+ 命名陷阱表；零厂商锁定 DAG 分层；跨端 100% Design Token；**新项目全量上限 + 存量老项目 JSON 基线棘轮（只减不增）**；防削弱契约守卫；后端 6 项静态安全守卫（日志 PII、运维默认 `--dry-run`、迁移只追加、契约防漂移、新增接口鉴权单测、有界批处理与重试）；双轨隔离、`git worktree` 并行纪律与 GitHub 留痕卫生 |
| [`tdd-and-redteam-verification`](./skills/tdd-and-redteam-verification/SKILL.md) | 开发核心功能、修复隐蔽 Bug、执行 `grill yourself` 自审或推送前交叉评审 | 突破「100% 行覆盖率全绿但线上翻车」的同作者 Mock 盲区：强制配套 **① 真实样本黄金语料 + `requires/ensures` 随机属性测试、② 底层 DB/存储调用计数探针（Spy）、③ 虚拟时钟 + 有界内存 + 对抗矩阵、④ 跨 CLI（`doubao` / `kimi` / `qwen` / `codex` / `claude`）异构只读 Diff 评审**；叠加 **防注水测试三件套**（AST 拦截零断言空壳测试、线上事故不变量锚点、高风险模块变异测试）与存量 `diff-100` 覆盖率棘轮 |
| [`release-and-quota-shields`](./skills/release-and-quota-shields/SKILL.md) | 配置 CI/CD 双环境发布、接入 Sentry、给非技术角色提供推内容工具、防护云存储/Serverless 或私仓 CI 计费 | `staging` 自动迁移部署 + 真 HTTP E2E 冒烟、`main` 手动合并 + 手动触发发生产；**私仓自托管执行机防计费守卫与内网镜像检出公理**；非技术协作者「零云密钥 CLI + 待上架草稿物理表隔离 + 物理禁删」；边缘缓存剥离 `?query` + `404` 短缓存防穿透、内容寻址单次读取与 `ETag 304`、零写库有界登录限流、外部环境公理巡检与 Sentry 风暴熔断 |
| [`ai-eval-gate`](./skills/ai-eval-gate/SKILL.md) | 在业务系统中开发或调整 Prompt、RAG 检索、Agent 工具调用、AI 路由或配置 AI 评测门禁 | 解决「单测测不出 Prompt 悄悄退化」的难题：**CI 内零费用确定性 Mock 离线评测集 + `baseline.json` 指标回退红灯拦截**（真实模型抽测解耦至手动/定时任务）；拒答越权、`No-Fabrication` 防编造、Schema 契约与 PII 脱敏 5 维评测；多厂商子进程凭据白名单隔离（500 轮随机属性测试）；防御性 Token 计费契约与配置解密优雅降级 |

---

## 快速安装

### 方式 1：克隆本仓并一键软链至本机已安装的 CLI（推荐）

`install.sh` 会将技能链接至 `~/.agents/skills/`（唯一真源），并自动检测本机已安装的 CLI 配置目录建立相对软链接，一处更新全端生效：

```bash
git clone https://github.com/dishangyijiao/agent-project-practices.git ~/dev/projects/agent-project-practices
bash ~/dev/projects/agent-project-practices/install.sh
```

支持自动识别与挂载的本机 CLI 目录：

- `~/.agents/skills/`（`codex`、`doubao`、`agy` 等通用标准目录）
- `~/.kimi-code/skills/`（Kimi Code CLI）
- `~/.qwen/skills/`（Qwen Code CLI）
- `~/.trae/skills/`（Trae CLI）
- `~/.doubao/skills/`（豆包 CLI）
- `~/.claude/skills/`（Claude Code）
- `~/.codex/skills/`（Codex CLI）
- `~/.gemini/config/skills/`（Gemini / Antigravity）
- `~/.cursor/skills/`（Cursor）

预览安装动作而不修改文件系统：

```bash
bash install.sh --dry-run
```

卸载本仓库创建的软链接：

```bash
bash install.sh --uninstall
```

### 方式 2：通过 `skills` CLI 安装

```bash
npx skills add dishangyijiao/agent-project-practices
```

### 方式 3：安装到单个项目仓库内（随团队 Git 共享）

```bash
bash install.sh --project /path/to/your-project
```

---

## 安装后 30 秒实测与新老项目裁剪

安装完成后，直接在任意 AI 编码 CLI 中用自然语言触发即可：

- **新项目开局**：「按 `project-architecture-harness` 规范给我初始化一个单仓全栈骨架，配好 `AGENTS.md` 和架构守卫单测。」
- **存量老项目渐进治理**：「这是存量项目，按 `project-architecture-harness` 的棘轮模式冻结现有历史债务基线，并为新增改动开启 `diff-100` 覆盖率与反压制守卫。」
- **推送前红队自审**：「用 `tdd-and-redteam-verification` 对刚才的改动执行 `grill yourself`，补齐随机属性不变量测试，再跑 `review-diff.sh`。」
- **AI 功能防退化**：「用 `ai-eval-gate` 为这个 AI 助手接口配一套零外部调用的离线 Mock 评测门禁和 `baseline.json`。」

---

## 跨 CLI 本地只读 Diff 评审工具

`skills/tdd-and-redteam-verification/scripts/review-diff.sh` 可在 `git push` 前提取当前分支增量 Diff（自动扫描新增明文密钥），并调用与编码模型不同的**第二套 CLI** 进行只读对抗审查：

```bash
# 自动挑选本机可用的异构 CLI（支持 doubao | kimi | qwen | codex | claude）
bash skills/tdd-and-redteam-verification/scripts/review-diff.sh --reviewer doubao

# 指定 Kimi 审查当前暂存区改动
bash skills/tdd-and-redteam-verification/scripts/review-diff.sh --staged --reviewer kimi
```

---

## 设计准则

1. **靠机械守卫管住 AI，不靠口头叮嘱**：凡是写进 `AGENTS.md` 的核心规矩（分层方向、裸色值、文件行数、死链、无过程垃圾），尽量配套自动化测试或脚本在本地与 CI 硬拦截。
2. **100% 覆盖率只是起点，正交验真才是护城河**：同一作者同时写实现和合成 Mock 时会共享错误假设；用真实生产语料、底层调用计数探针和异构红队打破同源盲区。
3. **渐进式披露（Progressive Disclosure）**：每个 `SKILL.md` 控制在 150 行以内，平时几乎不占上下文，仅在对应工程阶段按需加载 `references/` 与 `templates/`。

---

## 自检与贡献

```bash
bash tests/test-repo.sh
```

## 许可证

[MIT](./LICENSE)
