"""Write pcint2.bin (F100-F9E0, gaps as 00) from pcint2.hex. .bin has no address: load at &F100."""
import re
mem = {}
for line in open("pcint2.hex", encoding="utf-8"):
    m = re.match(r"([0-9A-F]{4})\s+((?:[0-9A-F]{2}\s)*[0-9A-F]{2})?", line)
    if m and m.group(2):
        a = int(m.group(1), 16)
        for i, b in enumerate(m.group(2).split()):
            mem[a + i] = int(b, 16)
lo, hi = min(mem), max(mem)
code_end = max(a for a in mem if a < 0xF900)
assert code_end < 0xF900 and 0xF900 in mem, "code overlaps the KTAB page"
print(f"code ends at {code_end:04X} (limit F8FF)")
open("pcint2.bin", "wb").write(bytes(mem.get(a, 0) for a in range(lo, hi + 1)))
print(f"pcint2.bin: {lo:04X}-{hi:04X} ({hi - lo + 1} bytes)")
