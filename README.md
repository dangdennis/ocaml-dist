# ocaml-dist

A prebuilt OCaml toolchain for Ubuntu 24.04 on x86_64, published as a GitHub release. Installing it is a download and an extract; nothing is compiled.

Each release holds an opam switch with the OCaml compiler, dune, ocamlfind, ocaml-lsp-server, ocamlformat, utop and odoc, and opam itself. `versions.env` names the exact versions.

## Install

Run as root. A C compiler (gcc) must be on the machine, because `ocamlopt` links with it.

```bash
tag=ocaml-5.5.2-r1
asset=$tag-linux-x86_64.tar.gz
base=https://github.com/dangdennis/ocaml-dist/releases/download/$tag
curl -fsSL -O "$base/$asset" -O "$base/$asset.sha256"
sha256sum -c "$asset.sha256"
tar -C / -xzf "$asset"
. /opt/ocaml/env.sh
```

`env.sh` puts the tools on `PATH` for the current shell. From a clone of this repository, `./install.sh` does the same steps and also writes a launcher for each tool into `/usr/local/bin`, so the tools work in every shell.

The tarball must be extracted to `/opt/ocaml`, the path it was built at.

## Add libraries

The toolchain is a normal opam switch:

```bash
opam install base alcotest
```

To have a library in every install, add it to `PACKAGES` in `versions.env` and publish a new release.

## Publish a new release

1. Change a version in `versions.env`, or raise `REVISION` when only the package list changes.
2. Push to `main`.

The `release` workflow builds the toolchain in an Ubuntu 24.04 container, installs the tarball in a second, clean container and runs `verify.sh` there, then publishes the release `ocaml-<version>-r<revision>`. A release that exists is never replaced.

## Files

| File | Purpose |
| --- | --- |
| `versions.env` | the versions of opam, OCaml and each package, and the release revision |
| `build.sh` | builds the switch at `/opt/ocaml` and packs it into `dist/` |
| `install.sh` | downloads a release, checks its SHA-256, extracts it and writes the launchers |
| `verify.sh` | builds, runs, tests and formats a small dune project with the installed tools |
