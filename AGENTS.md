# agent-project-practices 协作规范

本文件为仓库唯一 Agent 总纲（`CLAUDE.md` 仅通过 `@AGENTS.md` 引用，严禁维护双份规则；本文件硬上限 `<= 200` 行）。

## 1. 仓库定位

面向 **人 + AI 编码 Agent（`doubao`、`kimi`、`qwen`、`trae`、`claude`、`codex`、`agy`、`cursor`）** 的软件工程实战最佳实践技能包：

- `skills/project-architecture-harness/`：项目架构分层、存量棘轮治理、后端静态安全守卫、跨端 100% Design Token、`git worktree` 并行隔离与防熵增护栏。
- `skills/tdd-and-redteam-verification/`：TDD 与超越 100% 覆盖率假象的四层红队验真、防注水三件套（空壳拦截/事故锚点/变异测试）+ 跨 CLI（`doubao`、`kimi`、`qwen`、`codex`、`claude`）本地只读 Diff 评审脚本。
- `skills/release-and-quota-shields/`：Staging/Production 受控双环境发布、私仓自托管 CI 防计费守卫、非技术角色草稿物理表隔离投喂、可观测性与零账单防盗刷护盾。
- `skills/ai-eval-gate/`：AI / 大模型应用功能的确定性离线评测门禁（`--mock --gate`）、基线防退化、多厂商子进程凭据最小权限隔离与防御性 Token 计费契约。
- `install.sh`：将 `skills/*` 安装或软链至 `~/.agents/skills/`，并自动同步软链至本机已安装的 CLI（`claude`、`codex`、`agy`/`gemini`、`cursor`、`doubao`、`kimi`、`qwen`、`trae`）。

## 2. 铁律与红线

1. **严格脱敏（公开仓库最高红线）**：严禁出现任何真实业务项目名、客户或公司名称、真实域名、云账号 ID、本机绝对个人路径、真实公网/内网 IP 或密钥凭据。示例统一使用 `acme-app`、`example.com`、RFC 5737 测试网段（`198.51.100.x`、`203.0.113.x`）与 `$HOME`。
2. **可执行优于空谈**：每条工程规范必须配套可落地的检查项、代码契约或测试断言；单个 `SKILL.md` 保持精简（`<= 150` 行），详细细节下沉至 `references/`、脚本与 `templates/`。
3. **跨 CLI 通用格式**：所有技能严格遵循标准 `SKILL.md`（YAML frontmatter 仅保留通用字段 `name` 与 `description`），不依赖单一厂商私有扩展语法。
4. **语言与双语同步**：技能正文、参考文档与中文 `README.md` 使用克制、清晰的中文（代码标识符、CLI 参数、配置键名保持英文）；顶层 `README.md` 与 `README.en.md` 必须在同一提交中保持结构与语义同步。

## 3. 提交前门禁

每次修改后必须运行并通过全部自检：

```bash
bash tests/test-repo.sh
```
