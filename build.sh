#!/usr/bin/env bash
# Builds the toolchain for this machine's platform and packs it into dist/:
#   ocaml-<version>-r<revision>-<platform>.tar.gz         OCaml, dune and ocamlfind
#   ocaml-tools-<version>-r<revision>-<platform>.tar.gz   the files the editor tools add
# Both unpack to ocaml-<version>/ and work from any directory.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=versions.env
source "$ROOT/versions.env"
# shellcheck source=scripts/platform.sh
source "$ROOT/scripts/platform.sh"

# The same build directory on every run, because some files record the path.
BUILD=/tmp/ocaml-dist-build
PREFIX="$BUILD/opam/default"
TOP="ocaml-$OCAML_VERSION"
CORE="ocaml-$OCAML_VERSION-r$REVISION-$PLATFORM"
TOOLS="ocaml-tools-$OCAML_VERSION-r$REVISION-$PLATFORM"
export OPAMROOT="$BUILD/opam" OPAMROOTISOK=1 OPAMYES=1 OPAMSWITCH=default
# Binaries built on a new macOS also run on this version and later.
export MACOSX_DEPLOYMENT_TARGET=13.0

rm -rf "$BUILD" "$ROOT/dist"
mkdir -p "$BUILD" "$ROOT/dist"

case "$PLATFORM" in
  linux-x86_64) opam_asset="opam-$OPAM_VERSION-x86_64-linux" ;;
  linux-arm64) opam_asset="opam-$OPAM_VERSION-arm64-linux" ;;
  macos-arm64) opam_asset="opam-$OPAM_VERSION-arm64-macos" ;;
esac
opam="$BUILD/opam-bin"
curl -fsSL --retry 3 "https://github.com/ocaml/opam/releases/download/$OPAM_VERSION/$opam_asset" -o "$opam"
opam_sha256="OPAM_SHA256_${PLATFORM//-/_}"
sha256_check "${!opam_sha256}" "$opam"
chmod +x "$opam"

# The package index is one pinned commit, so the same versions.env resolves to the same
# packages on every build. opam checks each source archive against the hash in that index.
curl -fsSL --retry 3 "https://github.com/ocaml/opam-repository/archive/$OPAM_REPOSITORY_COMMIT.tar.gz" \
  -o "$BUILD/opam-repository.tar.gz"
tar -C "$BUILD" -xzf "$BUILD/opam-repository.tar.gz"
"$opam" init --bare --disable-sandboxing --no-setup default \
  "$BUILD/opam-repository-$OPAM_REPOSITORY_COMMIT"
"$opam" option --global 'archive-mirrors+="https://opam.ocaml.org/cache"'

# Without zstd compression, so the compiler links to no library outside the C library.
"$opam" switch create default \
  --packages="ocaml-variants.$OCAML_VERSION+options,ocaml-option-no-compression"
# shellcheck disable=SC2086
"$opam" install $CORE_PACKAGES

cat >"$PREFIX/env.sh" <<'ENV'
# Source this file from bash or zsh to put the toolchain on PATH:  . <directory>/env.sh
_ocaml_dist="$(cd "$(dirname "${BASH_SOURCE[0]:-${(%):-%x}}")" && pwd)"
export OCAMLFIND_CONF="$_ocaml_dist/lib/findlib.conf"
case ":$PATH:" in
  *":$_ocaml_dist/bin:"*) ;;
  *) export PATH="$_ocaml_dist/bin:$PATH" ;;
esac
unset _ocaml_dist
ENV

epoch="$(git -C "$ROOT" log -1 --format=%ct)"
python3 "$ROOT/scripts/pack.py" manifest "$PREFIX" >"$BUILD/core.json"
python3 "$ROOT/scripts/pack.py" tar "$PREFIX" "$TOP" "$ROOT/dist/$CORE.tar.gz" "$epoch"
"$opam" list --installed --columns=name,version --short >"$ROOT/dist/$CORE.packages.txt"

# shellcheck disable=SC2086
"$opam" install $TOOLS_PACKAGES

# utop reads the standard library from the path of the build directory. A launcher gives it
# the path of the directory that it runs from.
for tool in utop utop-full; do
  mv "$PREFIX/bin/$tool" "$PREFIX/bin/$tool.bin"
  cat >"$PREFIX/bin/$tool" <<LAUNCHER
#!/bin/sh
root="\$(cd "\$(dirname "\$0")/.." && pwd)"
OCAMLLIB="\$root/lib/ocaml" OCAMLFIND_CONF="\$root/lib/findlib.conf" exec "\$root/bin/$tool.bin" "\$@"
LAUNCHER
  chmod +x "$PREFIX/bin/$tool"
done

python3 "$ROOT/scripts/pack.py" tar "$PREFIX" "$TOP" "$ROOT/dist/$TOOLS.tar.gz" "$epoch" "$BUILD/core.json"
"$opam" list --installed --columns=name,version --short >"$ROOT/dist/$TOOLS.packages.txt"

ls -l "$ROOT/dist"
