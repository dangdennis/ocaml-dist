#!/usr/bin/env python3
"""Packs a directory into a tarball that depends only on the files in it.

    pack.py manifest <dir>                       print {path: hash} of every file as JSON
    pack.py tar <dir> <top> <out.tar.gz> <epoch> [<manifest.json>]

The entries are sorted, belong to root, and carry the time <epoch>, so the same files give
the same tarball on every run. With a manifest, the tarball holds only the files that are
new or changed since the manifest was made.
"""

import gzip
import hashlib
import json
import os
import stat
import sys
import tarfile

# opam's own records of the switch. They name the build directory and no tool reads them.
SKIP = {".opam-switch"}


def files(root):
    for directory, subdirs, names in os.walk(root):
        relative = os.path.relpath(directory, root)
        if relative == ".":
            subdirs[:] = [d for d in subdirs if d not in SKIP]
        subdirs.sort()
        for name in sorted(names + [d for d in subdirs if os.path.islink(os.path.join(directory, d))]):
            yield os.path.normpath(os.path.join(relative, name))


def fingerprint(path):
    if os.path.islink(path):
        return "link:" + os.readlink(path)
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    executable = bool(os.stat(path).st_mode & stat.S_IXUSR)
    return ("x:" if executable else "f:") + digest.hexdigest()


def manifest(root):
    return {path: fingerprint(os.path.join(root, path)) for path in files(root)}


def pack(root, top, out, epoch, before):
    with open(out, "wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw, compresslevel=6, mtime=0) as zipped:
            with tarfile.open(fileobj=zipped, mode="w", format=tarfile.PAX_FORMAT) as tar:
                # Every directory, so that an empty one such as lib/stublibs is unpacked too.
                # The tarball of new files leaves them out: its directories exist already.
                entries = set(files(root))
                if before is None:
                    for directory, _, _ in os.walk(root):
                        relative = os.path.relpath(directory, root)
                        if relative != "." and relative.split(os.sep)[0] not in SKIP:
                            entries.add(relative)
                for path in sorted(entries):
                    full = os.path.join(root, path)
                    if os.path.isdir(full) and not os.path.islink(full):
                        info = tarfile.TarInfo(top + "/" + path)
                        info.type = tarfile.DIRTYPE
                        info.mode = 0o755
                        info.uname = info.gname = "root"
                        info.mtime = epoch
                        tar.addfile(info)
                        continue
                    if before is not None and before.get(path) == fingerprint(full):
                        continue
                    info = tar.gettarinfo(full, arcname=top + "/" + path)
                    tar.inodes.clear()  # every hard link becomes a file of its own
                    info.uid = info.gid = 0
                    info.uname = info.gname = "root"
                    info.mtime = epoch
                    info.pax_headers = {}
                    if info.isreg():
                        info.mode = 0o755 if info.mode & stat.S_IXUSR else 0o644
                        with open(full, "rb") as handle:
                            tar.addfile(info, handle)
                    elif info.issym():
                        info.mode = 0o777
                        tar.addfile(info)
                    else:
                        raise SystemExit(f"error: {full} is not a file or a symbolic link")


def main(argv):
    if len(argv) == 3 and argv[1] == "manifest":
        json.dump(manifest(argv[2]), sys.stdout, indent=0, sort_keys=True)
        return
    if len(argv) in (6, 7) and argv[1] == "tar":
        before = None
        if len(argv) == 7:
            with open(argv[6]) as handle:
                before = json.load(handle)
        pack(argv[2], argv[3], argv[4], int(argv[5]), before)
        return
    raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv)
