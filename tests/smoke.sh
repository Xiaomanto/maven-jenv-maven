#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd -P)"
MVNENV="$ROOT_DIR/bin/mvnenv"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

export MVNENV_ROOT="$TMP_DIR/mvnenv-root"

mkdir -p "$TMP_DIR/apache-maven-3.8.8/bin" "$TMP_DIR/apache-maven-3.9.9/bin"

cat > "$TMP_DIR/apache-maven-3.8.8/bin/mvn" <<'MVN'
#!/usr/bin/env bash
if [[ "${1:-}" == "-v" || "${1:-}" == "--version" ]]; then
  echo "Apache Maven 3.8.8"
else
  echo "mvn-3.8.8 $*"
fi
MVN

cat > "$TMP_DIR/apache-maven-3.9.9/bin/mvn" <<'MVN'
#!/usr/bin/env bash
if [[ "${1:-}" == "-v" || "${1:-}" == "--version" ]]; then
  echo "Apache Maven 3.9.9"
else
  echo "mvn-3.9.9 $*"
fi
MVN

cat > "$TMP_DIR/apache-maven-3.8.8/bin/mvnDebug" <<'MVN'
#!/usr/bin/env bash
echo "mvnDebug-3.8.8"
MVN

cat > "$TMP_DIR/apache-maven-3.9.9/bin/mvnDebug" <<'MVN'
#!/usr/bin/env bash
echo "mvnDebug-3.9.9"
MVN

chmod +x "$TMP_DIR/apache-maven-3.8.8/bin/mvn" "$TMP_DIR/apache-maven-3.9.9/bin/mvn" \
  "$TMP_DIR/apache-maven-3.8.8/bin/mvnDebug" "$TMP_DIR/apache-maven-3.9.9/bin/mvnDebug"

"$MVNENV" add "$TMP_DIR/apache-maven-3.8.8" >/dev/null
"$MVNENV" add "$TMP_DIR/apache-maven-3.9.9" >/dev/null
"$MVNENV" global 3.9.9 >/dev/null

current_global=$("$MVNENV" current)
[[ "$current_global" == *"3.9.9"* ]]

WORKDIR="$TMP_DIR/project"
mkdir -p "$WORKDIR"
cd "$WORKDIR"
"$MVNENV" local 3.8.8 >/dev/null

current_local=$("$MVNENV" current)
[[ "$current_local" == *"3.8.8"* ]]

which_mvn=$("$MVNENV" which mvn)
[[ "$which_mvn" == *"3.8.8/bin/mvn" ]]

exec_out=$("$MVNENV" exec mvn test)
[[ "$exec_out" == "mvn-3.8.8 test" ]]

export MVNENV_VERSION=3.9.9
current_shell=$("$MVNENV" current)
[[ "$current_shell" == *"3.9.9"* ]]

"$MVNENV" rehash >/dev/null
shim_mvn_out=$(PATH="$MVNENV_ROOT/shims:$PATH" "$MVNENV_ROOT/shims/mvn" test)
[[ "$shim_mvn_out" == "mvn-3.9.9 test" ]]

# install command: download archive and auto-add version
mkdir -p "$TMP_DIR/dist/apache-maven-3.9.10/bin"
cat > "$TMP_DIR/dist/apache-maven-3.9.10/bin/mvn" <<'MVN'
#!/usr/bin/env bash
if [[ "${1:-}" == "-v" || "${1:-}" == "--version" ]]; then
  echo "Apache Maven 3.9.10"
else
  echo "mvn-3.9.10 $*"
fi
MVN

cat > "$TMP_DIR/dist/apache-maven-3.9.10/bin/mvnDebug" <<'MVN'
#!/usr/bin/env bash
echo "mvnDebug-3.9.10"
MVN
chmod +x "$TMP_DIR/dist/apache-maven-3.9.10/bin/mvn" "$TMP_DIR/dist/apache-maven-3.9.10/bin/mvnDebug"
tar -C "$TMP_DIR/dist" -czf "$TMP_DIR/apache-maven-3.9.10-bin.tar.gz" apache-maven-3.9.10

"$MVNENV" install --url "file://$TMP_DIR/apache-maven-3.9.10-bin.tar.gz" 3.9.10 >/dev/null
[[ -e "$MVNENV_ROOT/versions/3.9.10" ]]

unset MVNENV_VERSION
"$MVNENV" global 3.9.10 >/dev/null
installed_out=$("$MVNENV" exec mvn test)
[[ "$installed_out" == "mvn-3.9.10 test" ]]

echo "smoke test passed"
