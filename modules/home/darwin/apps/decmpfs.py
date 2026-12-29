"""Restore the files of an unpacked disk image that 7-Zip left compressed.

HFS+ and APFS can store a file compressed, with the data in its
resource fork and a `com.apple.decmpfs` attribute saying how. 7-Zip
decodes the zlib and LZVN kinds but not LZFSE ("Unsupported Method"):
for such a file it leaves an empty `NAME` beside `NAME:com.apple.decmpfs`
and `NAME:com.apple.ResourceFork`. This writes each such `NAME` from
its fork and prints its path; the run fails on a file that does not
come out at the size its attribute gives.

The attribute is `fpmc`, the kind and the file's size. A fork of kind
12 is a table of offsets, one per 64 KiB of the file and one for the
end, and then the blocks themselves: an LZFSE stream each, or the
bytes as they are after a 0xFF.

Usage: decmpfs.py LIBLZFSE DIRECTORY
"""

import argparse
import ctypes
import itertools
import struct
from pathlib import Path

ATTRIBUTE = ":com.apple.decmpfs"
FORK = ":com.apple.ResourceFork"
LZFSE_IN_FORK = 12
BLOCK = 65536
STORED = 0xFF


def restore(lzfse: ctypes.CDLL, attribute: Path) -> Path | None:
    """Write the file `attribute` describes; None when it is not ours."""
    header = attribute.read_bytes()
    magic, kind, size = struct.unpack_from("<4sIQ", header)
    if magic != b"fpmc" or kind != LZFSE_IN_FORK:
        return None
    name = attribute.with_name(attribute.name.removesuffix(ATTRIBUTE))
    out = ctypes.create_string_buffer(BLOCK)
    written = 0
    with (
        name.with_name(name.name + FORK).open("rb") as fork,
        name.open("wb") as target,
    ):
        (first,) = struct.unpack("<I", fork.read(4))
        count = first // 4
        fork.seek(0)
        offsets = struct.unpack(f"<{count}I", fork.read(first))
        for start, end in itertools.pairwise(offsets):
            fork.seek(start)
            block = fork.read(end - start)
            if block[0] == STORED:
                target.write(block[1:])
                written += len(block) - 1
                continue
            length = lzfse.lzfse_decode_buffer(
                out, BLOCK, block, len(block), None
            )
            if length == 0:
                message = f"{name}: block at {start} does not decode"
                raise SystemExit(message)
            target.write(out.raw[:length])
            written += length
    if written != size:
        message = f"{name}: {written} bytes, expected {size}"
        raise SystemExit(message)
    return name


def main() -> None:
    """Restore every LZFSE-compressed file under the directory."""
    parser = argparse.ArgumentParser()
    parser.add_argument("liblzfse")
    parser.add_argument("directory", type=Path)
    arguments = parser.parse_args()
    lzfse = ctypes.CDLL(arguments.liblzfse)
    lzfse.lzfse_decode_buffer.restype = ctypes.c_size_t
    lzfse.lzfse_decode_buffer.argtypes = [
        ctypes.c_char_p,
        ctypes.c_size_t,
        ctypes.c_char_p,
        ctypes.c_size_t,
        ctypes.c_void_p,
    ]
    for attribute in sorted(arguments.directory.rglob("*" + ATTRIBUTE)):
        name = restore(lzfse, attribute)
        if name is not None:
            print(name)


if __name__ == "__main__":
    main()
