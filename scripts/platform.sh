# Sourced by the other scripts. Sets PLATFORM and defines sha256_of and sha256_check.

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) PLATFORM=linux-x86_64 ;;
  Linux-aarch64 | Linux-arm64) PLATFORM=linux-arm64 ;;
  Darwin-arm64) PLATFORM=macos-arm64 ;;
  *)
    echo "error: no toolchain for $(uname -s) on $(uname -m)" >&2
    exit 1
    ;;
esac

# macOS has shasum and no sha256sum.
sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

# sha256_check <expected> <file>
sha256_check() {
  local actual
  actual="$(sha256_of "$2")"
  if [ "$actual" != "$1" ]; then
    echo "error: SHA-256 of $2 is $actual, expected $1" >&2
    exit 1
  fi
}
