#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
TARGET_DIR="${1:-$HOME/.local/bin}"
SHELL_NAME="$(basename "${SHELL:-}")"
MVNENV_BIN="$TARGET_DIR/mvnenv"

BLOCK_START="# >>> mvnenv initialize >>>"
BLOCK_END="# <<< mvnenv initialize <<<"

resolve_rc_file() {
  if [[ -n "${MVNENV_RC_FILE:-}" ]]; then
    printf '%s\n' "$MVNENV_RC_FILE"
    return 0
  fi

  case "$SHELL_NAME" in
    zsh)
      printf '%s\n' "$HOME/.zshrc"
      ;;
    bash)
      printf '%s\n' "$HOME/.bashrc"
      ;;
    *)
      # Fallback for unknown shells.
      printf '%s\n' "$HOME/.profile"
      ;;
  esac
}

write_init_block() {
  local rc_file="$1"
  local tmp
  local path_line
  local init_line
  local alias_line
  tmp="$(mktemp "${TMPDIR:-/tmp}/mvnenv-rc.XXXXXX")"
  path_line="export PATH=\"$TARGET_DIR:\$PATH\""
  init_line='eval "$(mvnenv init -)"'
  alias_line="alias mvn='mvnenv exec mvn'"

  if [[ -f "$rc_file" ]]; then
    awk -v start="$BLOCK_START" -v end="$BLOCK_END" \
      -v path_line="$path_line" -v init_line="$init_line" -v alias_line="$alias_line" '
      BEGIN { skip = 0 }
      {
        if ($0 == start) { skip = 1; next }
        if (skip && $0 == end) { skip = 0; next }
        if (!skip && $0 == "# mvnenv override") next
        if (!skip && $0 == path_line) next
        if (!skip && $0 == init_line) next
        if (!skip && $0 == alias_line) next
        if (!skip) print
      }
    ' "$rc_file" > "$tmp"
  fi

  if [[ -s "$tmp" ]]; then
    printf '\n' >> "$tmp"
  fi

  {
    printf '%s\n' "$BLOCK_START"
    printf '%s\n' "# Added by mvnenv installer"
    printf 'export PATH="%s:$PATH"\n' "$TARGET_DIR"
    printf '%s\n' 'eval "$(mvnenv init -)"'
    printf '%s\n' "alias mvn='mvnenv exec mvn'"
    printf '%s\n' "$BLOCK_END"
    printf '\n'
  } >> "$tmp"

  mkdir -p "$(dirname "$rc_file")"
  mv "$tmp" "$rc_file"
}

RC_FILE="$(resolve_rc_file)"

mkdir -p "$TARGET_DIR"
cp "$ROOT_DIR/bin/mvnenv" "$MVNENV_BIN"
chmod +x "$MVNENV_BIN"

write_init_block "$RC_FILE"
"$MVNENV_BIN" rehash >/dev/null

echo "Installed: $MVNENV_BIN"
echo "Configured shell rc: $RC_FILE"
echo ""
echo "Done. Open a new terminal, or run:"
echo "  source $RC_FILE"
