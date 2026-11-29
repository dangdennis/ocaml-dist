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
opam_bin="$tmp/opam-$OPAM_VERSION-x86_64-linux"
curl -fsSL "https://github.com/ocaml/opam/releases/download/$OPAM_VERSION/opam-$OPAM_VERSION-x86_64-linux" \
  -o "$opam_bin"
echo "$OPAM_SHA256  $opam_bin" | sha256sum -c -
chmod +x "$opam_bin"

# The package index is one pinned commit, so the same versions.env resolves to the same
# packages on every build. opam checks each source archive against the hash in that index.
curl -fsSL "https://github.com/ocaml/opam-repository/archive/$OPAM_REPOSITORY_COMMIT.tar.gz" \
  -o "$tmp/opam-repository.tar.gz"
tar -C "$tmp" -xzf "$tmp/opam-repository.tar.gz"
"$opam_bin" init --bare --disable-sandboxing --no-setup default \
  "$tmp/opam-repository-$OPAM_REPOSITORY_COMMIT"
"$opam_bin" option --global 'archive-mirrors+="https://opam.ocaml.org/cache"'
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

"$opam_bin" list --installed --columns=name,version --short >"$PREFIX/packages.txt"

# A tarball without the build time, the file order of the disk or the builder's user in it.
epoch="$(git -C "$ROOT" log -1 --format=%ct 2>/dev/null || date +%s)"
mkdir -p "$ROOT/dist"
tar -C / --sort=name --mtime="@$epoch" --owner=0 --group=0 --numeric-owner -cf - opt/ocaml |
  gzip -6 -n >"$ROOT/dist/$NAME.tar.gz"
(cd "$ROOT/dist" && sha256sum "$NAME.tar.gz" >"$NAME.tar.gz.sha256")
cp "$PREFIX/packages.txt" "$ROOT/dist/$NAME.packages.txt"
ls -lh "$ROOT/dist"
