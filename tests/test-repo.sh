#!/usr/bin/env bash
# Self-test suite for agent-project-practices:
#   1. Desensitization & secret leak guard
#   2. AGENTS.md <= 200 lines & CLAUDE.md single-source guard
#   3. Bilingual README.md <-> README.en.md sync guard
#   4. SKILL.md frontmatter, line-count (<= 150), and internal link integrity
#   5. Shell syntax check + isolated black-box tests for install.sh (all 8 CLIs) & review-diff.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

echo "==> [1/6] Checking strict desensitization & zero leaked paths/secrets..."
# Build forbidden regex dynamically so this test file itself does not false-trigger literal scans
P_HOME="/Users/""zhanghao"
P_P1="trilo""bite"
P_P2="Line""One"
P_P3="new-""magnet"
P_P4="que""ming"
P_P5="nowrite""code"
P_P6="constant""date"
FORBIDDEN_RE="(${P_HOME}|${P_P1}|${P_P2}|${P_P3}|${P_P4}|${P_P5}|${P_P6}|sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|sntrys_[A-Za-z0-9_]{20,})"

if grep -RInE --exclude-dir=.git "$FORBIDDEN_RE" . ; then
  fail "desensitization violation detected above"
fi

echo "==> [2/6] Checking AGENTS.md <= 200 lines & CLAUDE.md pointer..."
[[ -f AGENTS.md ]] || fail "AGENTS.md missing"
AGENTS_LINES="$(wc -l < AGENTS.md | tr -d ' ')"
(( AGENTS_LINES <= 200 )) || fail "AGENTS.md has $AGENTS_LINES lines (max 200)"
[[ -f CLAUDE.md ]] || fail "CLAUDE.md missing"
[[ "$(tr -d '[:space:]' < CLAUDE.md)" == "@AGENTS.md" ]] || fail "CLAUDE.md must only contain @AGENTS.md"

echo "==> [3/6] Checking paired README.md and README.en.md..."
[[ -f README.md && -f README.en.md ]] || fail "README.md and README.en.md must both exist"
grep -q "README.en.md" README.md || fail "README.md must link to README.en.md"
grep -q "README.md" README.en.md || fail "README.en.md must link to README.md"

echo "==> [4/6] Validating all skills/*/SKILL.md schemas, sizes & relative links..."
SKILL_COUNT=0
for skill_dir in skills/*/; do
  [[ -d "$skill_dir" ]] || continue
  skill_slug="$(basename "$skill_dir")"
  skill_file="${skill_dir}SKILL.md"
  [[ -f "$skill_file" ]] || fail "missing $skill_file"
  SKILL_COUNT=$((SKILL_COUNT + 1))

  lines="$(wc -l < "$skill_file" | tr -d ' ')"
  (( lines <= 150 )) || fail "$skill_file has $lines lines (max 150)"

  head -n 1 "$skill_file" | grep -qx -- "---" || fail "$skill_file missing YAML frontmatter start"
  grep -qx "name: $skill_slug" "$skill_file" || fail "$skill_file frontmatter name must match '$skill_slug'"
  grep -q "^description: ." "$skill_file" || fail "$skill_file missing non-empty description"

  grep -q "$skill_slug" README.md || fail "README.md missing skill '$skill_slug'"
  grep -q "$skill_slug" README.en.md || fail "README.en.md missing skill '$skill_slug'"

  # Verify relative Markdown links inside skill directory
  python3 - "$skill_file" <<'PY'
import pathlib, re, sys
md_path = pathlib.Path(sys.argv[1])
text = md_path.read_text(encoding="utf-8")
for target in re.findall(r"\[[^\]]+\]\(([^)#]+)\)", text):
    if target.startswith(("http://", "https://", "mailto:")):
        continue
    resolved = (md_path.parent / target).resolve()
    if not resolved.exists():
        print(f"Broken link in {md_path}: {target} -> {resolved}", file=sys.stderr)
        sys.exit(1)
PY
done
(( SKILL_COUNT >= 4 )) || fail "expected at least 4 skills, found $SKILL_COUNT"

# Validate JSON templates parse cleanly
python3 - <<'PY'
import json, pathlib
for p in pathlib.Path("skills").rglob("*.json.tmpl"):
    json.loads(p.read_text(encoding="utf-8"))
PY

echo "==> [5/6] Checking shell script syntax & black-box testing install.sh across 8 CLIs..."
bash -n install.sh
bash -n skills/tdd-and-redteam-verification/scripts/review-diff.sh
bash -n tests/test-repo.sh

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/agent-practices-test.XXXXXX")"
trap 'rm -rf "$SANDBOX"' EXIT

FAKE_HOME="$SANDBOX/home"
mkdir -p \
  "$FAKE_HOME/.claude" \
  "$FAKE_HOME/.codex" \
  "$FAKE_HOME/.gemini" \
  "$FAKE_HOME/.cursor" \
  "$FAKE_HOME/.kimi-code" \
  "$FAKE_HOME/.qwen" \
  "$FAKE_HOME/.trae" \
  "$FAKE_HOME/.doubao"

# Dry run must not write anything
bash install.sh --home "$FAKE_HOME" --dry-run >/dev/null
[[ ! -d "$FAKE_HOME/.agents/skills" ]] || fail "--dry-run must not create ~/.agents/skills"

# Real install into fake home -> every CLI dir must resolve to real SKILL.md!
bash install.sh --home "$FAKE_HOME" >/dev/null
for cli_skills in \
  "$FAKE_HOME/.agents/skills" \
  "$FAKE_HOME/.claude/skills" \
  "$FAKE_HOME/.codex/skills" \
  "$FAKE_HOME/.gemini/config/skills" \
  "$FAKE_HOME/.cursor/skills" \
  "$FAKE_HOME/.kimi-code/skills" \
  "$FAKE_HOME/.qwen/skills" \
  "$FAKE_HOME/.trae/skills" \
  "$FAKE_HOME/.doubao/skills"; do
  for s in project-architecture-harness tdd-and-redteam-verification release-and-quota-shields ai-eval-gate; do
    [[ -f "$cli_skills/$s/SKILL.md" ]] || fail "symlink broken or missing: $cli_skills/$s/SKILL.md"
  done
done

# Uninstall cleans up symlinks cleanly
bash install.sh --home "$FAKE_HOME" --uninstall >/dev/null
[[ ! -e "$FAKE_HOME/.kimi-code/skills/project-architecture-harness" ]] || fail "--uninstall failed to remove kimi symlink"
[[ ! -e "$FAKE_HOME/.agents/skills/project-architecture-harness" ]] || fail "--uninstall failed to remove canonical symlink"

# Project-scoped install test
FAKE_PROJ="$SANDBOX/proj"
mkdir -p "$FAKE_PROJ"
bash install.sh --project "$FAKE_PROJ" >/dev/null
[[ -f "$FAKE_PROJ/.claude/skills/project-architecture-harness/SKILL.md" ]] || fail "--project failed to link .claude/skills"
bash install.sh --project "$FAKE_PROJ" --uninstall >/dev/null
[[ ! -e "$FAKE_PROJ/.agents/skills/project-architecture-harness" ]] || fail "--project --uninstall failed"

echo "==> [6/6] Black-box testing review-diff.sh (dry-run, prompt output & secret blocker)..."
REVIEW_SH="$ROOT/skills/tdd-and-redteam-verification/scripts/review-diff.sh"
FAKE_REPO="$SANDBOX/git-repo"
mkdir -p "$FAKE_REPO"
git -C "$FAKE_REPO" init -q -b main
git -C "$FAKE_REPO" config user.email "dev@example.com"
git -C "$FAKE_REPO" config user.name "Dev"
echo "export const x = 1;" > "$FAKE_REPO/index.js"
git -C "$FAKE_REPO" add index.js
git -C "$FAKE_REPO" commit -qm "init"

git -C "$FAKE_REPO" checkout -qb feat/demo
echo "export const y = 2;" >> "$FAKE_REPO/index.js"
git -C "$FAKE_REPO" add index.js
git -C "$FAKE_REPO" commit -qm "feat: add y"

bash "$REVIEW_SH" --repo "$FAKE_REPO" --base main --dry-run | grep -q "dry-run ok" || fail "review-diff --dry-run failed"
bash "$REVIEW_SH" --repo "$FAKE_REPO" --base main --print-prompt | grep -q "export const y = 2;" || fail "review-diff --print-prompt missing diff"

# Inject fake secret token into staged diff -> review-diff.sh MUST fail closed (exit 1)!
FAKE_TOK="ghp_""1234567890abcdefghij1234567890"
echo "const leaked = '$FAKE_TOK';" >> "$FAKE_REPO/index.js"
git -C "$FAKE_REPO" add index.js
if bash "$REVIEW_SH" --repo "$FAKE_REPO" --staged --dry-run 2>/dev/null; then
  fail "review-diff.sh failed to block added plaintext secret!"
fi

echo "ALL CHECKS PASSED ($SKILL_COUNT skills verified across 8 CLI targets)."
