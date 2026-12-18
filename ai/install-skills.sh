#!/usr/bin/env bash
# Install toolkit skills into ./.agents/skills/ from skills.manifest.json.
#
# Authored skills ("self") are copied from ai/skills/ — works offline,
# including from a vendored subtree copy. Vendored skills are installed
# via the skills CLI at their pinned commits (needs network).
#
# Usage:
#   install-skills.sh [--tag NAME]... [--list] [--dry-run]
#
#   --tag NAME     Install only skills with this tag (repeatable);
#                  without --tag, installs everything
#   --list         Show skills and their tags, then exit
#   --dry-run      Show what would be installed without doing it

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFEST="$SCRIPT_DIR/skills.manifest.json"
SELF_DIR="$SCRIPT_DIR/skills"
TARGET_DIR="./.agents/skills"

SELECTED=()
LIST=0
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag) SELECTED+=("$2"); shift 2 ;;
    --list) LIST=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

# Emit one line per skill: name \t source \t comma-separated tags
rows="$(python3 -c "
import json, sys
for s in json.load(open('$MANIFEST'))['skills']:
    print('\t'.join([s['name'], s['source'], ','.join(s.get('tags', []))]))
")"

if [[ $LIST -eq 1 ]]; then
  printf '%s\n' "$rows" | while IFS=$'\t' read -r name source tags; do
    printf '%-35s %-12s %s\n' "$name" "[${tags:-none}]" "$source"
  done
  exit 0
fi

skills_cli() {
  if command -v skills >/dev/null 2>&1; then skills "$@"
  elif command -v pnpm >/dev/null 2>&1; then pnpm dlx skills "$@"
  else npx -y skills "$@"
  fi
}

wanted() {
  [[ ${#SELECTED[@]} -eq 0 ]] && return 0
  local tags_csv="$1" g
  for g in "${SELECTED[@]}"; do
    [[ ",$tags_csv," == *",$g,"* ]] && return 0
  done
  return 1
}

installed=0
FAILED=()
while IFS=$'\t' read -r name source tags_csv; do
  if ! wanted "$tags_csv"; then continue; fi

  if [[ "$source" == "self" ]]; then
    if [[ $DRY_RUN -eq 1 ]]; then echo "would copy  $name (self → $TARGET_DIR)"; continue; fi
    if [[ ! -d "$SELF_DIR/$name" ]]; then
      echo "FAILED    $name (not found in $SELF_DIR)" >&2
      FAILED+=("$name")
      continue
    fi
    mkdir -p "$TARGET_DIR"
    rm -rf "$TARGET_DIR/$name"
    cp -R "$SELF_DIR/$name" "$TARGET_DIR/$name"
    echo "copied    $name"
  else
    if [[ $DRY_RUN -eq 1 ]]; then echo "would add   $name ($source)"; continue; fi
    # Keep the CLI from consuming the remaining manifest rows on stdin.
    if ! skills_cli add "$source" --skill "$name" --copy --yes </dev/null; then
      echo "FAILED    $name ($source)" >&2
      FAILED+=("$name")
      continue
    fi
    echo "added     $name"
  fi
  installed=$((installed + 1))
done <<< "$rows"

[[ $DRY_RUN -eq 1 ]] && exit 0
echo "Installed $installed skill(s)"
if [[ ${#FAILED[@]} -gt 0 ]]; then
  echo "Failed: ${FAILED[*]}" >&2
  exit 1
fi
