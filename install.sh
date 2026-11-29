#!/usr/bin/env bash
# Installs a toolchain for this machine's platform. The script needs no other file, so it
# also runs straight from a download:  curl -fsSL <url of this file> | bash -s -- --tools latest
set -euo pipefail

REPO=dangdennis/ocaml-dist
WORKFLOW="$REPO/.github/workflows/release.yml"

usage() {
  cat >&2 <<'USAGE'
install.sh [options] <tag>                  download a release, for example ocaml-5.5.2-r3
install.sh [options] latest                 download the latest release
install.sh [options] --file <tarball> ...   unpack local tarballs, without a check

  --tools         also install the editor tools (ocamllsp, ocamlformat, utop, odoc)
  --prefix <dir>  where to unpack (default: ~/.local/share/ocaml-dist)
  --link <dir>    write a launcher for each tool into <dir>, for example ~/.local/bin

A download is checked before it is unpacked. Give the hashes that you trust in
OCAML_DIST_SHA256 and, with --tools, OCAML_DIST_TOOLS_SHA256. Without them, the GitHub CLI
must be installed, and each file is checked against its signed build attestation.
A C compiler (gcc or clang) must be on the machine, because ocamlopt links with it.
USAGE
  exit 2
}

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) PLATFORM=linux-x86_64 ;;
  Linux-aarch64 | Linux-arm64) PLATFORM=linux-arm64 ;;
  Darwin-arm64) PLATFORM=macos-arm64 ;;
  *)
    echo "error: no toolchain for $(uname -s) on $(uname -m)" >&2
    exit 1
    ;;
esac

# sha256_check <expected> <file>. macOS has shasum and no sha256sum.
sha256_check() {
  local actual
  if command -v sha256sum >/dev/null 2>&1; then
    actual="$(sha256sum "$2" | cut -d' ' -f1)"
  else
    actual="$(shasum -a 256 "$2" | cut -d' ' -f1)"
  fi
  if [ "$actual" != "$1" ]; then
    echo "error: SHA-256 of $2 is $actual, expected $1" >&2
    exit 1
  fi
}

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
  usage
fi
if [ "$tag" = latest ]; then
  # github.com/<repo>/releases/latest redirects to the page of the latest release.
  tag="$(curl -fsSLI -o /dev/null -w '%{url_effective}' "https://github.com/$REPO/releases/latest")"
  tag="${tag##*/}"
  echo "latest release: $tag"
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
