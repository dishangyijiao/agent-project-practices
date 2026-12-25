# Agent Project Practices

[简体中文](./README.md)

Field-tested **software engineering best-practice skills (`SKILL.md`)** distilled from real production full-stack projects built with AI coding agents. Designed to turn fragile verbal rules—architecture boundaries, test truthfulness beyond 100% line coverage, staged release safety, and zero-cost anti-abuse shields—into progressive, mechanically enforced agent workflows.

Works out of the box with **Doubao (`doubao`), Kimi (`kimi`), Qwen (`qwen`), Trae (`trae`), Claude Code (`claude`), Codex (`codex`), Antigravity / Gemini (`agy`), and Cursor (`cursor`)**.

---

## Included Skills (4 Core Skills)

| Skill | When It Triggers | Core Engineering Problems Solved |
| --- | --- | --- |
| [`project-architecture-harness`](./skills/project-architecture-harness/SKILL.md) | Bootstrapping a 0-to-1 project, retrofitting a legacy repo, drafting `AGENTS.md`, adding backend safety guards, or running parallel agents | Single-source `AGENTS.md` (`<= 200` lines) + Naming Traps; zero-vendor-lock-in acyclic DAG layering; cross-platform 100% Design Token enforcement; **Greenfield caps + Brownfield JSON baseline ratchets (monotonically non-increasing debt)**; anti-reward-hacking guard; 6 production static safety guards (log PII, `--dry-run` default on destructive commands, append-only migrations, schema/contract drift, new-endpoint auth tests, bounded batches/retries); dual-track & `git worktree` isolation + GitHub-first traceability |
| [`tdd-and-redteam-verification`](./skills/tdd-and-redteam-verification/SKILL.md) | Building core features, fixing subtle bugs, running `grill yourself` self-audits, or pre-push diff reviews | Breaks the same-author synthetic-mock blind spot behind "100% coverage green builds that still fail in production": **(1) Golden Corpus replay + `requires/ensures` property-based fuzzing, (2) DB/storage Resource-Call Spy invariants, (3) Deterministic clock + bounded-memory + adversarial matrices, (4) Cross-CLI read-only diff review**; plus **Anti-Hollow Test suite** (AST zero-assertion blocker, issue-linked Incident Invariant Anchors, Mutation Testing) and brownfield `diff-100` coverage ratchets |
| [`release-and-quota-shields`](./skills/release-and-quota-shields/SKILL.md) | Wiring staged CI/CD, adding Sentry, building safe authoring CLIs for non-engineers, or hardening serverless/cloud & private-repo CI quotas | Auto-deploy + live HTTP E2E smoke on `staging` vs manual merge + manual dispatch on `main`; **private-repo self-hosted CI billing guard & internal Git mirror PR checkout axiom**; zero-cloud-key draft CLI with physical draft-table isolation & no-delete boundaries; edge `?query` canonicalization + `404` anti-penetration cache, single-read content-addressed media + `ETag 304`, zero-DB-write bounded login rate limiting, external environment axiom audits, and Sentry flood circuit breaker |
| [`ai-eval-gate`](./skills/ai-eval-gate/SKILL.md) | Building or iterating on prompts, RAG retrieval, agent tool calling, AI routing, or CI evaluation gates | Prevents silent prompt/model regressions that unit tests miss: **zero-cost deterministic Mock offline eval suite + `baseline.json` regression gate in CI** (decoupling live LLM spot-checks to manual/scheduled runs); 5 core eval dimensions (refusal/policy safety, `No-Fabrication`, strict schema/tool contracts, PII scrubbing, shared cross-stack contracts); allowlist subprocess credential isolation across providers (500-trial property fuzzer); defensive Token cost parsing and graceful config decryption fallback |

---

## Quick Installation

### Option 1: Clone & Symlink Across All Local CLIs (Recommended)

`install.sh` links each skill into `~/.agents/skills/` as the single canonical source and automatically symlinks into every detected AI CLI directory on your machine:

```bash
git clone https://github.com/dishangyijiao/agent-project-practices.git ~/dev/projects/agent-project-practices
bash ~/dev/projects/agent-project-practices/install.sh
```

Auto-detected CLI skill directories:

- `~/.agents/skills/` (standard cross-agent path used by `codex`, `doubao`, `agy`, etc.)
- `~/.kimi-code/skills/` (Kimi Code CLI)
- `~/.qwen/skills/` (Qwen Code CLI)
- `~/.trae/skills/` (Trae CLI)
- `~/.doubao/skills/` (Doubao CLI)
- `~/.claude/skills/` (Claude Code)
- `~/.codex/skills/` (Codex CLI)
- `~/.gemini/config/skills/` (Gemini / Antigravity)
- `~/.cursor/skills/` (Cursor)

Preview changes without modifying disk:

```bash
bash install.sh --dry-run
```

Remove symlinks installed by this repository:

```bash
bash install.sh --uninstall
```

### Option 2: Install via `skills` CLI

```bash
npx skills add dishangyijiao/agent-project-practices
```

### Option 3: Install Into a Specific Project Repository

```bash
bash install.sh --project /path/to/your-project
```

---

## 30-Second Quick Try & Greenfield vs. Brownfield Adoption

After installing, trigger any skill naturally in your AI coding CLI:

- **Greenfield bootstrap**: "Use `project-architecture-harness` to scaffold a clean monorepo with `AGENTS.md` and automated architecture guard tests."
- **Brownfield retrofit**: "This is a legacy repo—apply `project-architecture-harness` ratchet mode to freeze current debt baselines and enforce `diff-100` coverage + anti-suppression guards on new changes."
- **Pre-push red-team check**: "Run `tdd-and-redteam-verification` to `grill yourself` on this diff, add property-based contract tests, and review with `review-diff.sh`."
- **AI feature regression gate**: "Use `ai-eval-gate` to build a zero-network deterministic mock eval suite and `baseline.json` CI gate for our assistant endpoints."

---

## Cross-CLI Local Read-Only Diff Reviewer

`skills/tdd-and-redteam-verification/scripts/review-diff.sh` extracts your local git diff before pushing, blocks newly added plaintext secrets, and invokes a **second heterogeneous AI CLI** in read-only mode to audit your changes:

```bash
# Run adversarial diff review using Doubao CLI (supports doubao | kimi | qwen | codex | claude)
bash skills/tdd-and-redteam-verification/scripts/review-diff.sh --reviewer doubao

# Review staged changes using Kimi CLI
bash skills/tdd-and-redteam-verification/scripts/review-diff.sh --staged --reviewer kimi
```

---

## Design Principles

1. **Mechanical guards over verbal reminders**: Every critical rule in `AGENTS.md` (DAG direction, zero raw hex colors, module line caps, dead links, clean workspace) should be backed by an automated test or CI check.
2. **100% coverage is the floor, orthogonal verification is the moat**: Same-author code and synthetic mocks share blind spots; combine real-world golden corpora, underlying resource-call spies, and heterogeneous red-team review.
3. **Progressive disclosure**: Keep every `SKILL.md` under 150 lines so idle context cost stays near zero; load `references/` and `templates/` only when relevant.

---

## Repository Self-Test

```bash
bash tests/test-repo.sh
```

## License

[MIT](./LICENSE)
