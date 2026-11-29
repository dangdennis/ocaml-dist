# ocaml-dist

A prebuilt OCaml toolchain for Ubuntu 24.04 on x86_64, published as a GitHub release. Installing it is a download and an extract; nothing is compiled.

Each release holds an opam switch with the OCaml compiler, dune, ocamlfind, ocaml-lsp-server, ocamlformat, utop and odoc, and opam itself. `versions.env` names the exact versions.

## Install

Run as root. A C compiler (gcc) must be on the machine, because `ocamlopt` links with it.

```bash
tag=ocaml-5.5.2-r2
sha256=<the SHA-256 from the release notes, after you have checked it once: see Verify>
asset=$tag-linux-x86_64.tar.gz
curl -fsSL -O "https://github.com/dangdennis/ocaml-dist/releases/download/$tag/$asset"
echo "$sha256  $asset" | sha256sum -c -
tar -C / -xzf "$asset"
. /opt/ocaml/env.sh
```

Keep the SHA-256 in your own script, as above. A hash that is downloaded from the same place as the tarball proves nothing, because whoever can replace one can replace the other.

`env.sh` puts the tools on `PATH` for the current shell. From a clone of this repository, `./install.sh <tag> <sha256>` does the same steps and also writes a launcher for each tool into `/usr/local/bin`, so the tools work in every shell.

The tarball must be extracted to `/opt/ocaml`, the path it was built at.

## Verify

Each release from `r2` on has a build attestation: a statement, signed through Sigstore with the identity of the workflow run, that `.github/workflows/release.yml` of this repository built the file with this hash from a given commit. Check a downloaded tarball with the GitHub CLI:

```bash
gh attestation verify ocaml-5.5.2-r2-linux-x86_64.tar.gz \
  --repo dangdennis/ocaml-dist \
  --signer-workflow dangdennis/ocaml-dist/.github/workflows/release.yml \
  --source-ref refs/heads/main
```

A pass means that the file came from that workflow on `main`, and was not uploaded by hand or changed later. Do this once for a release, then pin its SHA-256 where you install it.

What the build pins:

| Input | Pinned by |
| --- | --- |
| GitHub Actions | the commit of each action |
| Build container | the digest of the `ubuntu:24.04` image |
| opam | the SHA-256 of its binary, in `versions.env` |
| Package index | one commit of `ocaml/opam-repository`, in `versions.env` |
| Package sources | the hashes in that index, which opam checks |

The job that builds, and so runs the build scripts of every package, has a read-only token. Only the last job can sign and publish, and it first checks the tarball against the hash that the build job reported.

What is not covered:

- The build is not reproducible bit for bit. The apt packages of the build container are not pinned, and a second build has not been compared with the first.
- The attestation proves where the file was built. It does not prove that the sources are free of faults.

`<tag>.packages.txt` in each release lists every opam package in the switch with its version.

## Add libraries

The toolchain is a normal opam switch:

```bash
opam install base alcotest
```

The switch keeps the pinned package index that it was built from, and `opam update` does nothing. For newer packages, run `opam repository set-url default https://opam.ocaml.org` first.

To have a library in every install, add it to `PACKAGES` in `versions.env` and publish a new release.

## Publish a new release

1. Change a version in `versions.env`, or raise `REVISION` when only the package list changes.
2. Push to `main`.

The `release` workflow builds the toolchain in an Ubuntu 24.04 container, installs the tarball in a second, clean container and runs `verify.sh` there, then signs the attestation and publishes the release `ocaml-<version>-r<revision>`. The workflow never replaces a release that exists.

To move to a newer package index, set `OPAM_REPOSITORY_COMMIT` to a newer commit of `ocaml/opam-repository`.

## Files

| File | Purpose |
| --- | --- |
| `versions.env` | the versions of opam, OCaml and each package, and the release revision |
| `build.sh` | builds the switch at `/opt/ocaml` and packs it into `dist/` |
| `install.sh` | downloads a release, checks it against the SHA-256 you give, extracts it and writes the launchers |
| `verify.sh` | builds, runs, tests and formats a small dune project with the installed tools |
