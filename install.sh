#!/usr/bin/env bash
# Symlink skills from this repository into ~/.agents/skills (canonical source)
# and fan out relative symlinks to installed AI coding CLIs (claude, codex, agy, cursor, doubao, kimi, qwen, trae).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_SRC_DIR="$SCRIPT_DIR/skills"

DRY_RUN=0
UNINSTALL=0
PROJECT_DIR=""
TARGET_HOME="${AGENT_SKILLS_HOME:-$HOME}"

usage() {
  cat <<'EOF'
Usage: bash install.sh [options]

Options:
  --dry-run             Print planned symlink actions without modifying disk
  --uninstall           Remove symlinks pointing to this repository
  --project <dir>       Install into a target project's .agents/skills (+ .claude/skills symlink)
  --home <dir>          Override target $HOME directory (for isolated testing)
  -h, --help            Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --uninstall) UNINSTALL=1; shift ;;
    --project) PROJECT_DIR="$2"; shift 2 ;;
    --home) TARGET_HOME="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "error: unknown option '$1'" >&2; usage >&2; exit 2 ;;
  esac
done

SKILL_NAMES=()
for d in "$SKILLS_SRC_DIR"/*/; do
  [[ -f "${d}SKILL.md" ]] || continue
  SKILL_NAMES+=("$(basename "$d")")
done

if [[ ${#SKILL_NAMES[@]} -eq 0 ]]; then
  echo "error: no valid skills found in $SKILLS_SRC_DIR" >&2
  exit 1
fi

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] $*"
  else
    "$@"
  fi
}

link_skill() {
  local src="$1"
  local dst="$2"
  if [[ "$UNINSTALL" -eq 1 ]]; then
    if [[ -L "$dst" ]]; then
      run_cmd rm -f "$dst"
      echo "removed: $dst"
    fi
    return
  fi
  run_cmd mkdir -p "$(dirname "$dst")"
  run_cmd ln -sfn "$src" "$dst"
  echo "linked:  $dst -> $src"
}

# Mode A: Project-scoped installation
if [[ -n "$PROJECT_DIR" ]]; then
  [[ -d "$PROJECT_DIR" ]] || { echo "error: project directory '$PROJECT_DIR' does not exist" >&2; exit 1; }
  PROJ_ROOT="$(cd "$PROJECT_DIR" && pwd)"
  for name in "${SKILL_NAMES[@]}"; do
    if [[ "$UNINSTALL" -eq 1 ]]; then
      if [[ -d "$PROJ_ROOT/.agents/skills/$name" || -L "$PROJ_ROOT/.agents/skills/$name" ]]; then
        run_cmd rm -rf "$PROJ_ROOT/.agents/skills/$name"
        echo "removed: $PROJ_ROOT/.agents/skills/$name"
      fi
    else
      run_cmd mkdir -p "$PROJ_ROOT/.agents/skills"
      run_cmd rm -rf "$PROJ_ROOT/.agents/skills/$name"
      run_cmd cp -R "$SKILLS_SRC_DIR/$name" "$PROJ_ROOT/.agents/skills/$name"
      echo "copied:  $PROJ_ROOT/.agents/skills/$name"
    fi
  done
  if [[ "$UNINSTALL" -eq 0 && ! -e "$PROJ_ROOT/.claude/skills" ]]; then
    run_cmd mkdir -p "$PROJ_ROOT/.claude"
    run_cmd ln -sfn "../.agents/skills" "$PROJ_ROOT/.claude/skills"
    echo "linked:  $PROJ_ROOT/.claude/skills -> ../.agents/skills"
  fi
  exit 0
fi

# Mode B: Machine-global multi-CLI installation
CANONICAL_DIR="$TARGET_HOME/.agents/skills"
for name in "${SKILL_NAMES[@]}"; do
  link_skill "$SKILLS_SRC_DIR/$name" "$CANONICAL_DIR/$name"
done

# Fan out relative symlinks from ~/.agents/skills/<name> to every detected CLI root
# Tuple format: "<cli_parent_dir_to_detect>|<skills_subdir>|<relative_prefix_to_dot_agents>"
CLI_TARGETS=(
  "$TARGET_HOME/.claude|$TARGET_HOME/.claude/skills|../../.agents/skills"
  "$TARGET_HOME/.codex|$TARGET_HOME/.codex/skills|../../.agents/skills"
  "$TARGET_HOME/.gemini|$TARGET_HOME/.gemini/config/skills|../../../.agents/skills"
  "$TARGET_HOME/.cursor|$TARGET_HOME/.cursor/skills|../../.agents/skills"
  "$TARGET_HOME/.kimi-code|$TARGET_HOME/.kimi-code/skills|../../.agents/skills"
  "$TARGET_HOME/.qwen|$TARGET_HOME/.qwen/skills|../../.agents/skills"
  "$TARGET_HOME/.trae|$TARGET_HOME/.trae/skills|../../.agents/skills"
  "$TARGET_HOME/.doubao|$TARGET_HOME/.doubao/skills|../../.agents/skills"
)

for entry in "${CLI_TARGETS[@]}"; do
  IFS='|' read -r detect_dir skills_dir rel_prefix <<< "$entry"
  if [[ -d "$detect_dir" ]]; then
    for name in "${SKILL_NAMES[@]}"; do
      link_skill "$rel_prefix/$name" "$skills_dir/$name"
    done
  fi
done
