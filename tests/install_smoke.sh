#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd -P)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

export HOME="$TMP_DIR/home"
export SHELL="/bin/zsh"
mkdir -p "$HOME"

INSTALL_BIN_DIR="$HOME/.local/bin"

"$ROOT_DIR/install.sh" "$INSTALL_BIN_DIR" >/dev/null

[[ -x "$INSTALL_BIN_DIR/mvnenv" ]]
[[ -f "$HOME/.zshrc" ]]
[[ -x "$HOME/.mvnenv/shims/mvn" ]]
[[ -x "$HOME/.mvnenv/shims/mvnDebug" ]]

rg -n "^# >>> mvnenv initialize >>>$" "$HOME/.zshrc" >/dev/null
grep -Fx "export PATH=\"$INSTALL_BIN_DIR:\$PATH\"" "$HOME/.zshrc" >/dev/null
grep -Fx 'eval "$(mvnenv init -)"' "$HOME/.zshrc" >/dev/null
grep -Fx "alias mvn='mvnenv exec mvn'" "$HOME/.zshrc" >/dev/null

# Running installer twice should keep only one managed block.
"$ROOT_DIR/install.sh" "$INSTALL_BIN_DIR" >/dev/null

count_start=$(rg -n "^# >>> mvnenv initialize >>>$" "$HOME/.zshrc" | wc -l | tr -d ' ')
count_end=$(rg -n "^# <<< mvnenv initialize <<<$" "$HOME/.zshrc" | wc -l | tr -d ' ')
[[ "$count_start" == "1" ]]
[[ "$count_end" == "1" ]]

echo "install smoke test passed"
