#!/usr/bin/env bash
# Installs a published toolchain to /opt/ocaml and puts its tools on PATH.
#   install.sh <tag> <sha256>       a release, for example ocaml-5.5.2-r2, checked against
#                                   the SHA-256 that you give
#   install.sh --file <tarball>     a local tarball, without a download or a check
# Take the SHA-256 from a place you trust, not from the release you download: the README
# shows how to check a release against its build attestation.
# Run as root on Ubuntu 24.04, x86_64. A C compiler (gcc) must be present for ocamlopt to link.
set -euo pipefail

REPO=dangdennis/ocaml-dist

if [ "${1:-}" = "--file" ] && [ -n "${2:-}" ]; then
  tarball="$2"
elif [ -n "${1:-}" ] && [ -n "${2:-}" ]; then
  tag="$1"
  sha256="$2"
  tmp="$(mktemp -d)"
  tarball="$tmp/$tag-linux-x86_64.tar.gz"
  curl -fsSL --retry 3 "https://github.com/$REPO/releases/download/$tag/$tag-linux-x86_64.tar.gz" \
    -o "$tarball"
  echo "$sha256  $tarball" | sha256sum -c -
else
  echo "usage: install.sh <tag> <sha256> | install.sh --file <tarball>" >&2
  exit 2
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
