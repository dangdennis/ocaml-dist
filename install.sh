#!/usr/bin/env bash
# Installs a published toolchain to /opt/ocaml and puts its tools on PATH.
#   install.sh                      the release that versions.env names
#   install.sh <tag>                a given release, for example ocaml-5.5.2-r1
#   install.sh --file <tarball>     a local tarball, without a download
# Run as root on Ubuntu 24.04, x86_64. A C compiler (gcc) must be present for ocamlopt to link.
set -euo pipefail

REPO=dangdennis/ocaml-dist
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ "${1:-}" = "--file" ]; then
  tarball="$2"
else
  if [ -n "${1:-}" ]; then
    tag="$1"
  else
    # shellcheck source=versions.env
    source "$ROOT/versions.env"
    tag="ocaml-$OCAML_VERSION-r$REVISION"
  fi
  tmp="$(mktemp -d)"
  asset="$tag-linux-x86_64.tar.gz"
  base="https://github.com/$REPO/releases/download/$tag"
  curl -fsSL "$base/$asset" -o "$tmp/$asset"
  curl -fsSL "$base/$asset.sha256" -o "$tmp/$asset.sha256"
  (cd "$tmp" && sha256sum -c "$asset.sha256")
  tarball="$tmp/$asset"
fi

rm -rf /opt/ocaml
tar -C / -xzf "$tarball"

# A launcher for each tool, so the tools work in shells that do not source env.sh.
for tool in /opt/ocaml/opam/default/bin/* /opt/ocaml/bin/opam; do
  launcher="/usr/local/bin/$(basename "$tool")"
  printf '#!/bin/sh\n. /opt/ocaml/env.sh\nexec %s "$@"\n' "$tool" >"$launcher"
  chmod +x "$launcher"
done
# Login shells also get the switch on PATH, which covers tools that opam installs later.
if [ -d /etc/profile.d ]; then
  echo '. /opt/ocaml/env.sh' >/etc/profile.d/ocaml.sh
fi

ocaml -version
