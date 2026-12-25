#!/usr/bin/env bash
# Cross-CLI local read-only adversarial diff review wrapper.
# Supports domestic & international AI CLIs: doubao | kimi | qwen | codex | claude
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: bash review-diff.sh [options]

Extract local git diff, verify zero added plaintext secrets, and invoke a
secondary AI CLI in read-only review mode before pushing.

Options:
  --repo <dir>          Target git repository (default: current directory)
  --base <ref>          Base git ref for branch diff (default: origin/staging -> origin/main -> main)
  --staged              Review staged changes (git diff --cached)
  --working             Review uncommitted tracked changes (git diff HEAD)
  --reviewer <cli>      Reviewer CLI: doubao | kimi | qwen | codex | claude (default: auto-detect)
  --force               Run review even when diff only touches Markdown (*.md)
  --dry-run             Verify diff, secret scan, and target CLI without invoking model
  --print-prompt        Print assembled review prompt to stdout and exit (pipe to any tool)
  -h, --help            Show this help message
EOF
}

REPO_DIR="."
BASE_REF=""
MODE="branch"
REVIEWER="${REVIEWER_CLI:-}"
FORCE=0
DRY_RUN=0
PRINT_PROMPT=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo) REPO_DIR="$2"; shift 2 ;;
    --base) BASE_REF="$2"; shift 2 ;;
    --staged) MODE="staged"; shift ;;
    --working) MODE="working"; shift ;;
    --reviewer) REVIEWER="$2"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    --print-prompt) PRINT_PROMPT=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "error: unknown option '$1'" >&2; usage >&2; exit 2 ;;
  esac
done

REPO_ROOT="$(git -C "$REPO_DIR" rev-parse --show-toplevel 2>/dev/null)" || {
  echo "error: '$REPO_DIR' is not inside a git working tree" >&2
  exit 1
}

if [[ "$MODE" == "branch" && -z "$BASE_REF" ]]; then
  for candidate in origin/staging origin/main staging main origin/master master; do
    if git -C "$REPO_ROOT" rev-parse -q --verify "$candidate" >/dev/null 2>&1; then
      BASE_REF="$candidate"
      break
    fi
  done
  [[ -n "$BASE_REF" ]] || {
    echo "error: could not detect base branch; pass --base <ref> or --staged/--working" >&2
    exit 1
  }
fi

case "$MODE" in
  staged)
    DIFF_TEXT="$(git -C "$REPO_ROOT" diff --cached)"
    CHANGED_FILES="$(git -C "$REPO_ROOT" diff --cached --name-only)"
    ;;
  working)
    DIFF_TEXT="$(git -C "$REPO_ROOT" diff HEAD)"
    CHANGED_FILES="$(git -C "$REPO_ROOT" diff HEAD --name-only)"
    ;;
  branch)
    DIFF_TEXT="$(git -C "$REPO_ROOT" diff "${BASE_REF}...HEAD")"
    CHANGED_FILES="$(git -C "$REPO_ROOT" diff --name-only "${BASE_REF}...HEAD")"
    ;;
esac

if [[ -z "$CHANGED_FILES" ]]; then
  echo "[review-diff] No changes detected ($MODE). Skipping."
  exit 0
fi

# 1. Fail-closed check for forbidden secret files or added high-entropy secret tokens
if echo "$CHANGED_FILES" | grep -Eq '(^|/)\.env($|\.(local|production|staging))|(^|/)\.dev\.vars$'; then
  echo "VERDICT: BLOCK — secret env file detected in changed files:" >&2
  echo "$CHANGED_FILES" | grep -E '(^|/)\.env|(^|/)\.dev\.vars' >&2
  exit 1
fi

ADDED_LINES="$(printf '%s\n' "$DIFF_TEXT" | grep -E '^\+[^+]' || true)"
if printf '%s\n' "$ADDED_LINES" | grep -Eq '(sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|sntrys_[A-Za-z0-9_]{20,}|AKIA[0-9A-Z]{16}|-----BEGIN (RSA|EC|OPENSSH|PRIVATE) KEY-----)'; then
  echo "VERDICT: BLOCK — probable plaintext secret token or private key detected in added lines." >&2
  exit 1
fi

# 2. Skip pure-Markdown diffs unless --force is set
NON_MD_FILES="$(echo "$CHANGED_FILES" | grep -Ev '\.md$' || true)"
if [[ -z "$NON_MD_FILES" && "$FORCE" -eq 0 ]]; then
  echo "[review-diff] Markdown-only diff; skipping model call (pass --force to override)."
  exit 0
fi

# 3. Auto-detect available reviewer CLI if not specified
if [[ -z "$REVIEWER" ]]; then
  for candidate in doubao kimi codex claude qwen; do
    if command -v "$candidate" >/dev/null 2>&1; then
      REVIEWER="$candidate"
      break
    fi
  done
fi

PROMPT_TMP="$(mktemp "${TMPDIR:-/tmp}/review-diff-prompt.XXXXXX")"
OUT_TMP="$(mktemp "${TMPDIR:-/tmp}/review-diff-out.XXXXXX")"
trap 'rm -f "$PROMPT_TMP" "$OUT_TMP"' EXIT

cat >"$PROMPT_TMP" <<EOF
You are an independent READ-ONLY adversarial security and correctness code reviewer.
STRICT CONSTRAINT: Do NOT edit, create, or delete any files, and do NOT run mutating git commands.

Review the following git diff and check specifically for:
1. Tenant/role authorization bypasses, IDOR, CSRF, XSS, or path traversal.
2. Same-author synthetic mock blind spots (tests passing at 100% coverage while missing real schema/protocol contracts, edge-cache query busting, header spoofing, or CAS race conditions).
3. Unbounded memory maps, N+1 or double storage/DB calls, or uncapped payload/CPU bombs.
4. Breaking changes to public routes, database migrations, or fail-open integrity checks.

Output concise findings in Chinese with file:line references, and end with an exact final line:
VERDICT: PASS
or
VERDICT: BLOCK

=== CHANGED FILES ===
$CHANGED_FILES

=== GIT DIFF ===
$DIFF_TEXT
EOF

if [[ "$PRINT_PROMPT" -eq 1 ]]; then
  cat "$PROMPT_TMP"
  exit 0
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[review-diff] dry-run ok | mode=$MODE | reviewer=${REVIEWER:-none} | files=$(echo "$CHANGED_FILES" | wc -l | tr -d ' ')"
  exit 0
fi

[[ -n "$REVIEWER" ]] || {
  echo "error: no supported reviewer CLI found in PATH (tried: doubao, kimi, codex, claude, qwen)" >&2
  exit 1
}
command -v "$REVIEWER" >/dev/null 2>&1 || {
  echo "error: requested reviewer '$REVIEWER' is not installed in PATH" >&2
  exit 1
}

BEFORE_STATE="$(git -C "$REPO_ROOT" status --porcelain)"

case "$REVIEWER" in
  doubao)
    doubao -C "$REPO_ROOT" -p - <"$PROMPT_TMP" | tee "$OUT_TMP"
    ;;
  kimi)
    (cd "$REPO_ROOT" && kimi -p "$(cat "$PROMPT_TMP")") | tee "$OUT_TMP"
    ;;
  qwen)
    (cd "$REPO_ROOT" && qwen -p "$(cat "$PROMPT_TMP")") | tee "$OUT_TMP"
    ;;
  codex)
    codex exec -C "$REPO_ROOT" --sandbox read-only - <"$PROMPT_TMP" | tee "$OUT_TMP"
    ;;
  claude)
    (cd "$REPO_ROOT" && claude -p --allowedTools "Read,Grep,Glob" <"$PROMPT_TMP") | tee "$OUT_TMP"
    ;;
  *)
    echo "error: unsupported --reviewer '$REVIEWER' (expected: doubao | kimi | qwen | codex | claude)" >&2
    exit 2
    ;;
esac

AFTER_STATE="$(git -C "$REPO_ROOT" status --porcelain)"
if [[ "$BEFORE_STATE" != "$AFTER_STATE" ]]; then
  echo "error: read-only reviewer '$REVIEWER' mutated the working tree! Inspect 'git status'." >&2
  exit 3
fi

if grep -Eq '^VERDICT:[[:space:]]*BLOCK' "$OUT_TMP"; then
  exit 1
fi
