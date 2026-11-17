"""Print ntdll's heap failure record (RtlpHeapFailureInfo) from a heap-corruption dump.

    python tools/heap_failure.py <file.dmp>

On a 0xc0000374 crash the exception's first parameter points at the record: the failure type,
the heap, the bad block, its neighbours, the expected header and the stack that found it.
Then each block named there is shown with 64 bytes either side (needs a full dump).
"""
import struct
import sys
import logging

logging.disable(logging.CRITICAL)
from minidump.minidumpfile import MinidumpFile

TYPES = ["internal", "unknown", "generic", "entry_corruption", "multiple_entries_corruption",
         "virtual_block_corruption", "buffer_overrun", "buffer_underrun", "block_not_busy",
         "invalid_argument", "usage_after_free", "cross_heap_operation", "freelists_corruption",
         "listentry_corruption", "lfh_bitmap_mismatch", "segment_lfh_bitmap_corruption",
         "segment_lfh_double_free", "vs_subsegment_corruption", "null_heap", "allocation_limit",
         "commit_limit", "invalid_allocation_type"]

mf = MinidumpFile.parse(sys.argv[1])
reader = mf.get_reader()
mods = sorted(((m.baseaddress, m.size, m.name.split("\\")[-1]) for m in mf.modules.modules))


def where(addr):
    for base, size, name in mods:
        if base <= addr < base + size:
            return "%s+%x" % (name, addr - base)
    return ""


def read(addr, n):
    try:
        return reader.read(addr, n)
    except Exception:
        return None


def show(label, addr, before=64, after=64):
    data = read(addr - before, before + after)
    print("%s %016x" % (label, addr))
    if data is None:
        print("    (not in the dump)")
        return
    for i in range(0, len(data), 16):
        row = data[i:i + 16]
        words = " ".join("%016x" % struct.unpack_from("<Q", row, j)[0] for j in range(0, len(row) - 7, 8))
        text = "".join(chr(b) if 32 <= b < 127 else "." for b in row)
        mark = "<-" if addr - before + i <= addr < addr - before + i + 16 else "  "
        print("  %s %016x  %s  %s" % (mark, addr - before + i, words, text))


rec = mf.exception.exception_records[0].ExceptionRecord
info = rec.ExceptionInformation[0]
print("exception %s, record at %016x (%s)" % (rec.ExceptionCode, info, where(info)))
raw = read(info, 0x168)
if raw is None:
    sys.exit("record not in the dump")
version, size, ftype = struct.unpack_from("<III", raw, 0)
heap, address, p1, p2, p3, prev, nxt = struct.unpack_from("<7Q", raw, 0x10)
print("version %d, size %d, type %d (%s)" % (version, size, ftype, TYPES[ftype] if ftype < len(TYPES) else "?"))
print("heap %016x  block %016x  params %x %x %x" % (heap, address, p1, p2, p3))
print("previous block %016x  next block %016x" % (prev, nxt))
print("expected header encoded %s  decoded %s" % (raw[0x48:0x58].hex(), raw[0x58:0x68].hex()))
print("stack that found it:")
for i in range(32):
    pc = struct.unpack_from("<Q", raw, 0x68 + i * 8)[0]
    if pc:
        print("  %016x %s" % (pc, where(pc)))
for label, a in (("previous", prev), ("block", address), ("next", nxt)):
    if a:
        show(label, a)
