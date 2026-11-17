"""Every thread of a minidump in one line each: where it stood and which modules its stack holds.

    python tools/dump_threads.py <file.dmp> [module substring ...]

A stack scan, not an unwind: the modules are the ones with return-address candidates in the
first 32 KB of the thread's stack, newest first, repeats folded. With substrings given, only
threads whose stacks hold a matching module are listed (case-insensitive), e.g.
    python tools/dump_threads.py crash.dmp bridge ue4ss lua
"""
import struct
import sys
import logging

logging.disable(logging.CRITICAL)
from minidump.minidumpfile import MinidumpFile

mf = MinidumpFile.parse(sys.argv[1])
want = [w.lower() for w in sys.argv[2:]]
reader = mf.get_reader()
mods = sorted(((m.baseaddress, m.size, m.name.split("\\")[-1]) for m in mf.modules.modules))


def where(addr):
    lo, hi = 0, len(mods) - 1
    while lo <= hi:
        mid = (lo + hi) // 2
        base, size, name = mods[mid]
        if addr < base:
            hi = mid - 1
        elif addr >= base + size:
            lo = mid + 1
        else:
            return name, addr - base
    return None, None


crash_tid = mf.exception.exception_records[0].ThreadId if mf.exception else None
for t in mf.threads.threads:
    rip = rsp = None
    try:
        ctx = t.ContextObject
        rip, rsp = ctx.Rip, ctx.Rsp
    except Exception:
        pass
    start = t.Stack.StartOfMemoryRange
    size = t.Stack.MemoryLocation.DataSize
    if not rsp or not (start <= rsp < start + size):
        rsp = start
    try:
        data = reader.read(rsp, min(start + size - rsp, 0x8000))
    except Exception:
        data = b""
    chain = []
    for i in range(0, len(data) - 8, 8):
        n, off = where(struct.unpack_from("<Q", data, i)[0])
        if n and (not chain or chain[-1][0] != n):
            chain.append((n, off))
    names = [n for n, _ in chain]
    if want and not any(w in n.lower() for n in names for w in want):
        continue
    n, off = where(rip) if rip else (None, None)
    here = "%s+%x" % (n, off) if n else (hex(rip) if rip else "?")
    mark = " <- crashed" if t.ThreadId == crash_tid else ""
    print("thread %6d at %s%s" % (t.ThreadId, here, mark))
    print("    " + " < ".join("%s+%x" % c for c in chain[:14]))
