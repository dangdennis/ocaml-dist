# ocaml-dist

Prebuilt OCaml for Linux and macOS, published as GitHub releases. Installing it is a download and an extract; nothing is compiled.

This is a small, unofficial project. It exists until OCaml has official binary distributions, and it will stay simple.

| Platform | Built on | Runs on |
| --- | --- | --- |
| `linux-x86_64` | Ubuntu 22.04 | Linux with glibc 2.35 or later |
| `linux-arm64` | Ubuntu 22.04 | Linux with glibc 2.35 or later |
| `macos-arm64` | macOS 15 | macOS 13 or later, Apple silicon |

Each release has two tarballs for each platform:

| Tarball | Contents |
| --- | --- |
| `ocaml-<version>-r<revision>-<platform>.tar.gz` | the OCaml compiler, dune and ocamlfind |
| `ocaml-tools-<version>-r<revision>-<platform>.tar.gz` | ocaml-lsp-server, ocamlformat, utop and odoc |

Both unpack to one directory, `ocaml-<version>/`, which works from any path. The tools tarball holds only the files that the tools add, so it needs the compiler tarball of the same release.

`versions.env` names the exact versions. opam builds the toolchain and is not in the tarballs.

## Install

A C compiler (gcc or clang) must be on the machine, because `ocamlopt` links with it. On macOS, `xcode-select --install` provides one.

One line installs the latest release, with the editor tools:

```bash
curl -fsSL https://raw.githubusercontent.com/dangdennis/ocaml-dist/main/install.sh | bash -s -- --tools latest
```

Then put it on `PATH` in the current bash or zsh, and add the same line to your shell profile to keep it:

```bash
. ~/.local/share/ocaml-dist/ocaml-5.5.2/env.sh
```

The script needs the [GitHub CLI](https://cli.github.com/), signed in: it checks each download against its signed build attestation before it unpacks anything. It runs the `install.sh` of `main`, so read that file first if you want to know what the line does.

Options go after `--`:

| Option | Effect |
| --- | --- |
| `latest`, or a tag such as `ocaml-5.5.2-r3` | which release to install |
| `--tools` | also install ocaml-lsp-server, ocamlformat, utop and odoc |
| `--prefix <dir>` | unpack somewhere other than `~/.local/share/ocaml-dist` |
| `--link <dir>` | write a launcher for each tool into `<dir>`, for example `~/.local/bin`, so no `env.sh` is needed |

Without the GitHub CLI, name a release and give its hashes yourself, from a place that you trust. This is the form for CI and container setup scripts:

```bash
curl -fsSL https://raw.githubusercontent.com/dangdennis/ocaml-dist/main/install.sh |
  OCAML_DIST_SHA256=<hash> OCAML_DIST_TOOLS_SHA256=<hash> bash -s -- --tools ocaml-5.5.2-r3
```

From a clone of this repository, `./install.sh` takes the same options.

By hand, the steps are a download, a check and an extract:

```bash
asset=ocaml-5.5.2-r3-linux-x86_64.tar.gz
curl -fsSLO "https://github.com/dangdennis/ocaml-dist/releases/download/ocaml-5.5.2-r3/$asset"
echo "<hash>  $asset" | sha256sum -c -        # macOS: shasum -a 256 -c -
mkdir -p ~/.local/share/ocaml-dist && tar -C ~/.local/share/ocaml-dist -xzf "$asset"
```

## Verify

Each tarball has a build attestation: a statement, signed through [Sigstore](https://www.sigstore.dev/) with the identity of the workflow run, that `.github/workflows/release.yml` of this repository built the file with this hash from a given commit. Check a download with the GitHub CLI:

```bash
gh attestation verify ocaml-5.5.2-r3-linux-x86_64.tar.gz \
  --repo dangdennis/ocaml-dist \
  --signer-workflow dangdennis/ocaml-dist/.github/workflows/release.yml \
  --source-ref refs/heads/main
```

A pass means that the file came from that workflow on `main`, and was not uploaded by hand or changed later. Then read the workflow and the scripts at that commit to see what ran.

A SHA-256 proves something only when it comes from a place that the publisher of the file cannot change. Check a release once against its attestation, then keep the hash in your own install script. The `SHA256SUMS` file of a release is a convenience and detects a damaged download; it is not proof on its own.

### What the build pins

| Input | Pinned by |
| --- | --- |
| GitHub Actions | the commit of each action |
| Linux build container | the digest of the `ubuntu:22.04` image |
| opam | the SHA-256 of its binary for each platform, in `versions.env` |
| Package index | one commit of `ocaml/opam-repository`, in `versions.env` |
| Package sources | the hashes in that index, which opam checks |

### How a release is made

- The jobs that build, and so run the build scripts of every package, have a read-only token.
- Each tarball is unpacked and tested on a clean machine that did not build it: a newer Ubuntu, a newer macOS, and a different path.
- Only the last job can sign and publish. No release is uploaded by hand.
- Releases are immutable: a published tag and its files cannot be changed. A fault is fixed by a new revision.
- `main` takes changes through pull requests only.

### What is not covered

- The build is not yet proven to be reproducible bit for bit. The apt packages of the Linux container and the tools of the macOS runner are not pinned, and a second build has not been compared with the first.
- The macOS build runs on a GitHub-hosted runner without a container, so it depends on the Xcode version of that runner.
- opam runs the package build scripts without its sandbox. The runner is discarded after each job.
- The attestation proves where a file was built. It does not prove that the sources are free of faults.
- `ocaml-5.5.2-r1` and `ocaml-5.5.2-r2` are earlier, Linux-only releases that unpack to `/opt/ocaml`. `r1` has no attestation, and both were published before releases were immutable.

Each tarball has a `.packages.txt` file beside it in the release, which lists every opam package in the build with its version.

## Add libraries

The tarballs hold no opam switch. Two ways to get libraries:

- **dune package management** downloads and builds the dependencies of a project. See the dune documentation.
- **opam** can use this compiler instead of building one: with the toolchain on `PATH`, run `opam switch create my-switch ocaml-system`.

## Publish a new release

1. Change a version in `versions.env`, or raise `REVISION` when only the package list changes.
2. Open a pull request. The workflow builds and checks every platform, and publishes nothing.
3. Merge it. The workflow builds again on `main`, signs the attestations and publishes `ocaml-<version>-r<revision>`.

To move to a newer package index, set `OPAM_REPOSITORY_COMMIT` to a newer commit of `ocaml/opam-repository`.

## Files

| File | Purpose |
| --- | --- |
| `versions.env` | the versions of OCaml, opam and each package, and the release revision |
| `build.sh` | builds the toolchain for this machine's platform and packs both tarballs into `dist/` |
| `scripts/pack.py` | writes a tarball that depends only on the files in it, not on the time or the builder |
| `scripts/platform.sh` | detects the platform and checks SHA-256 hashes, for `build.sh` |
| `install.sh` | downloads a release, checks it, unpacks it and writes the launchers; it needs no other file |
| `verify.sh` | builds, runs and tests a small dune project with the installed toolchain |

## Security

Report a vulnerability in private through the **Security** tab of this repository ("Report a vulnerability"). See [SECURITY.md](SECURITY.md).
