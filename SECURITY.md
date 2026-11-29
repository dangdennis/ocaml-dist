# Security

## Report a vulnerability

Report it in private: open the **Security** tab of this repository and choose **Report a vulnerability**. Do not open a public issue for it.

Things worth a report:

- a release file that does not pass `gh attestation verify`, or whose hash differs from the one in its release notes;
- a way to publish or change a release without the `release` workflow on `main`;
- a build input that is not pinned and that the README does not list under "What is not covered".

A vulnerability in OCaml, opam or one of the packaged tools belongs to that project. Report it there, and tell us too if a release here should be rebuilt.

## Supported releases

Only the latest release is maintained. A fix is a new revision; published releases are never changed.
