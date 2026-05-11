#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd -P)"

usage() {
  cat <<'USAGE'
Usage: scripts/publish_homebrew_tap.sh --owner <github-owner> --version <x.y.z> [options]

Options:
  --source-repo <name>   Source repo name (default: current directory name)
  --tap <name>           Tap suffix name. Repo will be homebrew-<name> (default: mvnenv)
  --formula-name <name>  Formula filename/name (default: mvnenv)
  --source-url <url>     Source tarball URL (default: GitHub tag archive URL)
  --tag <tag>            Git tag name (default: v<version>)
  --tap-dir <path>       Local clone dir for tap (default: temporary directory)
  --commit-message <msg> Commit message (default: <formula-name> <version>)
  --dry-run              Generate formula and print info without git push
  -h, --help             Show this help

Example:
  scripts/publish_homebrew_tap.sh --owner yourname --version 0.1.0
USAGE
}

err() {
  echo "publish-homebrew: $*" >&2
  exit 1
}

note() {
  echo "publish-homebrew: $*"
}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || err "missing command: $1"
}

class_name_for_formula() {
  local name="$1"
  local p
  local out=""
  IFS='-' read -r -a p <<<"$name"
  local item
  for item in "${p[@]}"; do
    item="${item//_/ }"
    local sub
    for sub in $item; do
      out+="$(tr '[:lower:]' '[:upper:]' <<<"${sub:0:1}")${sub:1}"
    done
  done
  printf '%s\n' "$out"
}

GITHUB_OWNER=""
SOURCE_REPO="$(basename "$ROOT_DIR")"
TAP_SUFFIX="mvnenv"
FORMULA_NAME="mvnenv"
SOURCE_URL=""
VERSION=""
TAG=""
TAP_DIR=""
COMMIT_MESSAGE=""
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --owner)
      [[ $# -ge 2 ]] || err "--owner requires a value"
      GITHUB_OWNER="$2"
      shift 2
      ;;
    --source-repo)
      [[ $# -ge 2 ]] || err "--source-repo requires a value"
      SOURCE_REPO="$2"
      shift 2
      ;;
    --tap)
      [[ $# -ge 2 ]] || err "--tap requires a value"
      TAP_SUFFIX="$2"
      shift 2
      ;;
    --formula-name)
      [[ $# -ge 2 ]] || err "--formula-name requires a value"
      FORMULA_NAME="$2"
      shift 2
      ;;
    --source-url)
      [[ $# -ge 2 ]] || err "--source-url requires a value"
      SOURCE_URL="$2"
      shift 2
      ;;
    --version)
      [[ $# -ge 2 ]] || err "--version requires a value"
      VERSION="$2"
      shift 2
      ;;
    --tag)
      [[ $# -ge 2 ]] || err "--tag requires a value"
      TAG="$2"
      shift 2
      ;;
    --tap-dir)
      [[ $# -ge 2 ]] || err "--tap-dir requires a value"
      TAP_DIR="$2"
      shift 2
      ;;
    --commit-message)
      [[ $# -ge 2 ]] || err "--commit-message requires a value"
      COMMIT_MESSAGE="$2"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      err "unknown option: $1"
      ;;
  esac
done

[[ -n "$GITHUB_OWNER" ]] || err "--owner is required"
[[ -n "$VERSION" ]] || err "--version is required"
[[ "$FORMULA_NAME" =~ ^[a-z0-9@._+-]+$ ]] || err "invalid formula name: $FORMULA_NAME"

if [[ -z "$TAG" ]]; then
  TAG="v$VERSION"
fi

if [[ -z "$SOURCE_URL" ]]; then
  SOURCE_URL="https://github.com/$GITHUB_OWNER/$SOURCE_REPO/archive/refs/tags/$TAG.tar.gz"
fi

if [[ -z "$COMMIT_MESSAGE" ]]; then
  COMMIT_MESSAGE="$FORMULA_NAME $VERSION"
fi

TAP_REPO="homebrew-$TAP_SUFFIX"
REPO_FULL="$GITHUB_OWNER/$TAP_REPO"
HOMEPAGE_URL="https://github.com/$GITHUB_OWNER/$SOURCE_REPO"
FORMULA_CLASS="$(class_name_for_formula "$FORMULA_NAME")"
[[ -n "$FORMULA_CLASS" ]] || err "unable to derive formula class"

require_cmd curl
require_cmd shasum
require_cmd git

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mvnenv-homebrew.XXXXXX")"
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

ARCHIVE_PATH="$TMP_DIR/source.tar.gz"
FORMULA_PATH="$TMP_DIR/$FORMULA_NAME.rb"

note "downloading source archive: $SOURCE_URL"
curl --fail --location --silent --show-error --output "$ARCHIVE_PATH" "$SOURCE_URL"
SHA256="$(shasum -a 256 "$ARCHIVE_PATH" | awk '{print $1}')"

cat > "$FORMULA_PATH" <<FORMULA
class $FORMULA_CLASS < Formula
  desc "Maven version manager inspired by jenv"
  homepage "$HOMEPAGE_URL"
  url "$SOURCE_URL"
  sha256 "$SHA256"
  license "MIT"

  def install
    bin.install "bin/mvnenv"
    prefix.install "install.sh"
    prefix.install "README.md"
    prefix.install "LICENSE.txt"
  end

  test do
    output = shell_output("#{bin}/mvnenv help")
    assert_match "Usage: mvnenv <command>", output
  end
end
FORMULA

note "generated formula:"
cat "$FORMULA_PATH"

echo ""
note "sha256: $SHA256"

if [[ $DRY_RUN -eq 1 ]]; then
  note "dry-run enabled; skip repo/push"
  exit 0
fi

require_cmd gh
if ! gh auth status -h github.com >/dev/null 2>&1; then
  err "gh is not logged in. run: gh auth login"
fi

if [[ -z "$TAP_DIR" ]]; then
  TAP_DIR="$TMP_DIR/$TAP_REPO"
fi

if [[ ! -d "$TAP_DIR/.git" ]]; then
  if ! gh repo view "$REPO_FULL" >/dev/null 2>&1; then
    note "creating repository: $REPO_FULL"
    gh repo create "$REPO_FULL" --public --description "Homebrew tap for $FORMULA_NAME"
  fi
  note "cloning tap repo: $REPO_FULL"
  gh repo clone "$REPO_FULL" "$TAP_DIR"
fi

mkdir -p "$TAP_DIR/Formula"
cp "$FORMULA_PATH" "$TAP_DIR/Formula/$FORMULA_NAME.rb"

(
  cd "$TAP_DIR"
  if ! git diff --quiet -- Formula/$FORMULA_NAME.rb; then
    git add "Formula/$FORMULA_NAME.rb"
    git commit -m "$COMMIT_MESSAGE"
    git push origin HEAD
    note "pushed formula to https://github.com/$REPO_FULL"
  else
    note "no formula changes to commit"
  fi
)

note "install command: brew install $GITHUB_OWNER/$TAP_SUFFIX/$FORMULA_NAME"
