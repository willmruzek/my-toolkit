#!/usr/bin/env bash
# Inject my-toolkit rules into a project's AGENTS.md as a managed block.
#
# The block is delimited by markers so re-running replaces it in place —
# run again after updating the toolkit to refresh a project's rules.
# YAML frontmatter is stripped; agent-specific scoping doesn't apply
# inside AGENTS.md.
#
# Usage:
#   install-rules.sh [--target FILE] [--rule NAME]... [--check]
#
#   --target FILE   File to inject into (default: ./AGENTS.md)
#   --rule NAME     Install only the named rule(s) (repeatable); default: all
#   --check         Exit non-zero if the managed block is missing or stale

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RULES_DIR="$SCRIPT_DIR/rules"
TARGET="./AGENTS.md"
CHECK=0
SELECTED=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target) TARGET="$2"; shift 2 ;;
    --rule) SELECTED+=("$2"); shift 2 ;;
    --check) CHECK=1; shift ;;
    -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

SHA="$(git -C "$SCRIPT_DIR" rev-parse --short HEAD 2>/dev/null || echo unknown)"
START="<!-- my-toolkit:rules:start sha=${SHA} -->"
END="<!-- my-toolkit:rules:end -->"

# Collect rule files (stable alphabetical order), filtered by --rule if given.
FILES=()
if [[ ${#SELECTED[@]} -gt 0 ]]; then
  for name in "${SELECTED[@]}"; do
    f="$RULES_DIR/$name.md"
    [[ -f "$f" ]] || { echo "No such rule: $name" >&2; exit 2; }
    FILES+=("$f")
  done
else
  while IFS= read -r f; do FILES+=("$f"); done \
    < <(find "$RULES_DIR" -maxdepth 1 -name '*.md' | sort)
fi

# Build the block: strip YAML frontmatter from each rule file.
CONTENT=""
for f in "${FILES[@]}"; do
  CONTENT+="$(awk '
    NR==1 && /^---$/ { in_fm=1; next }
    in_fm && /^---$/ { in_fm=0; next }
    !in_fm { print }
  ' "$f")"$'\n\n'
done

BLOCK="${START}"$'\n\n'"${CONTENT%$'\n\n'}"$'\n\n'"${END}"

if [[ $CHECK -eq 1 ]]; then
  if [[ ! -f "$TARGET" ]] || ! grep -q 'my-toolkit:rules:start' "$TARGET"; then
    echo "STALE: no managed rules block in $TARGET" >&2
    exit 1
  fi
  current="$(awk '/my-toolkit:rules:start/,/my-toolkit:rules:end/' "$TARGET")"
  if [[ "$current" == "$BLOCK" ]]; then
    echo "OK: $TARGET rules block is up to date"
    exit 0
  fi
  echo "STALE: rules block in $TARGET differs from toolkit (sha $SHA)" >&2
  exit 1
fi

touch "$TARGET"

if grep -q 'my-toolkit:rules:start' "$TARGET"; then
  block_file="$TARGET.block.tmp"
  trap 'rm -f "$block_file"' EXIT
  printf '%s\n' "$BLOCK" > "$block_file"
  awk -v block_file="$block_file" '
    /my-toolkit:rules:start/ { while ((getline l < block_file) > 0) print l; skip=1; next }
    /my-toolkit:rules:end/   { skip=0; next }
    !skip                    { print }
  ' "$TARGET" > "$TARGET.tmp" && mv "$TARGET.tmp" "$TARGET"
  echo "Updated rules block in $TARGET (sha $SHA)"
else
  printf '\n%s\n' "$BLOCK" >> "$TARGET"
  echo "Appended rules block to $TARGET (sha $SHA)"
fi
