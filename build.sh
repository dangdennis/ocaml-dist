#!/usr/bin/env bash
# Builds the OCaml toolchain at /opt/ocaml and packs it into dist/.
# Run as root on the OS the tarball is for (Ubuntu 24.04, x86_64). The tarball only works
# when it is extracted to the same path, /opt/ocaml.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=versions.env
source "$ROOT/versions.env"

PREFIX=/opt/ocaml
NAME="ocaml-$OCAML_VERSION-r$REVISION-linux-x86_64"
export OPAMROOT="$PREFIX/opam" OPAMROOTISOK=1 OPAMYES=1 OPAMSWITCH=default

if [ -e "$PREFIX" ]; then
  echo "error: $PREFIX already exists; remove it before building" >&2
  exit 1
fi

tmp="$(mktemp -d)"
curl -fsSL https://opam.ocaml.org/install.sh -o "$tmp/install.sh"
(cd "$tmp" && sh install.sh --download-only --version "$OPAM_VERSION")

opam_bin="$tmp/opam-$OPAM_VERSION-x86_64-linux"
chmod +x "$opam_bin"
"$opam_bin" init --bare --disable-sandboxing --no-setup
"$opam_bin" switch create default "ocaml-base-compiler.$OCAML_VERSION"
# shellcheck disable=SC2086
"$opam_bin" install $PACKAGES
"$opam_bin" clean --all-switches --download-cache --logs --switch-cleanup

# opam itself ships in the tarball, so `opam install <library>` works after extraction.
mkdir -p "$PREFIX/bin"
install -m 755 "$opam_bin" "$PREFIX/bin/opam"

# Sourced by shells, and read by the launchers that install.sh writes.
cat >"$PREFIX/env.sh" <<'ENV'
export OPAMROOT=/opt/ocaml/opam OPAMROOTISOK=1 OPAMSWITCH=default
case ":$PATH:" in
  *:/opt/ocaml/opam/default/bin:*) ;;
  *) export PATH="/opt/ocaml/opam/default/bin:/opt/ocaml/bin:$PATH" ;;
esac
ENV

cp "$ROOT/versions.env" "$PREFIX/versions.env"

mkdir -p "$ROOT/dist"
tar -C / -cf - opt/ocaml | gzip -6 >"$ROOT/dist/$NAME.tar.gz"
(cd "$ROOT/dist" && sha256sum "$NAME.tar.gz" >"$NAME.tar.gz.sha256")
ls -lh "$ROOT/dist"
