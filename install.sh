#!/usr/bin/env bash
# Installs a toolchain for this machine's platform.
#
#   install.sh [options] <tag>                    download a release, for example ocaml-5.5.2-r3
#   install.sh [options] --file <tarball> ...     unpack local tarballs, without a check
#
#   --tools         also install the editor tools (ocamllsp, ocamlformat, utop, odoc)
#   --prefix <dir>  where to unpack (default: ~/.local/share/ocaml-dist)
#   --link <dir>    write a launcher for each tool into <dir>, for example ~/.local/bin
#
# A download is checked before it is unpacked. Give the hashes that you trust in
# OCAML_DIST_SHA256 and, with --tools, OCAML_DIST_TOOLS_SHA256. Without them, the GitHub CLI
# must be installed, and each file is checked against its signed build attestation.
# A C compiler (gcc or clang) must be on the machine, because ocamlopt links with it.
set -euo pipefail

REPO=dangdennis/ocaml-dist
WORKFLOW="$REPO/.github/workflows/release.yml"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/platform.sh
source "$ROOT/scripts/platform.sh"

prefix="$HOME/.local/share/ocaml-dist"
link=""
tools=false
tag=""
tarballs=()
while [ $# -gt 0 ]; do
  case "$1" in
    --tools) tools=true ;;
    --prefix) prefix="$2" && shift ;;
    --link) link="$2" && shift ;;
    --file) tarballs+=("$2") && shift ;;
    -*) echo "error: unknown option $1" >&2 && exit 2 ;;
    *) tag="$1" ;;
  esac
  shift
done
if [ -z "$tag" ] && [ ${#tarballs[@]} -eq 0 ]; then
  sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi

# fetch <asset> <expected SHA-256 or empty>
fetch() {
  local file="$tmp/$1"
  curl -fsSL --retry 3 "https://github.com/$REPO/releases/download/$tag/$1" -o "$file"
  if [ -n "$2" ]; then
    sha256_check "$2" "$file"
  elif command -v gh >/dev/null 2>&1; then
    gh attestation verify "$file" --repo "$REPO" --signer-workflow "$WORKFLOW" \
      --source-ref refs/heads/main >/dev/null
  else
    echo "error: cannot check $1: set OCAML_DIST_SHA256 or install the GitHub CLI" >&2
    exit 1
  fi
  tarballs+=("$file")
}

if [ -n "$tag" ]; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  fetch "$tag-$PLATFORM.tar.gz" "${OCAML_DIST_SHA256:-}"
  if $tools; then
    fetch "ocaml-tools-${tag#ocaml-}-$PLATFORM.tar.gz" "${OCAML_DIST_TOOLS_SHA256:-}"
  fi
fi

mkdir -p "$prefix"
# An absolute path, because the launchers and the messages below name it.
prefix="$(cd "$prefix" && pwd)"
# Every tarball unpacks to ocaml-<version>/, and its name starts with that version.
name="$(basename "${tarballs[0]}")"
name="${name#ocaml-tools-}"
name="${name#ocaml-}"
top="ocaml-${name%%-r[0-9]*}"
root="$prefix/$top"
# The compiler tarball replaces an earlier install; a tools tarball alone adds to it.
case "$(basename "${tarballs[0]}")" in
  ocaml-tools-*) ;;
  *) rm -rf "$root" ;;
esac
for tarball in "${tarballs[@]}"; do
  tar -C "$prefix" -xzf "$tarball"
done

if [ -n "$link" ]; then
  mkdir -p "$link"
  link="$(cd "$link" && pwd)"
  for tool in "$root"/bin/*; do
    case "$tool" in *.bin) continue ;; esac
    launcher="$link/$(basename "$tool")"
    cat >"$launcher" <<LAUNCHER
#!/bin/sh
OCAMLFIND_CONF="$root/lib/findlib.conf" PATH="$root/bin:\$PATH" exec "$tool" "\$@"
LAUNCHER
    chmod +x "$launcher"
  done
fi

"$root/bin/ocaml" -version
echo "installed to $root"
echo "to use it in a shell:  . $root/env.sh"
