#!/usr/bin/env python3
"""Convert the SVF subset used by mbist.svf into the testbench CSV.
Supports TRST, STATE RESET/IDLE, SIR, SDR, RUNTEST n TCK (ENDIR/ENDDR = IDLE)."""
import re, sys
text = re.sub(r"(!|//).*", "", open(sys.argv[1]).read())
rows = []  # [trst, tms, tdi, tdo, mask, repeat]

def cyc(tms, tdi=0, tdo=0, mask=0, rep=1, trst=1):
    rows.append([trst, tms, tdi, tdo, mask, rep])

for stmt in filter(None, (s.strip() for s in text.split(";"))):
    w = stmt.split()
    if w[0] in ("FREQUENCY", "ENDIR", "ENDDR"):
        continue
    if w[0] == "TRST":
        if w[1] == "ON": cyc(1, trst=0, rep=3)
        else:            cyc(1, rep=2)
    elif w[0] == "STATE":
        if w[1] == "RESET": cyc(1, rep=5)
        else:               cyc(0)
    elif w[0] == "RUNTEST":
        cyc(0, rep=int(w[w.index("TCK") - 1]))
    elif w[0] in ("SIR", "SDR"):
        n = int(w[1])
        f = {k: int(v, 16) for k, v in re.findall(r"(TDI|TDO|MASK)\s*\((\w+)\)", stmt)}
        cyc(1)
        if w[0] == "SIR": cyc(1)
        cyc(0); cyc(0)
        for i in range(n):
            m = (f.get("MASK", (1 << n) - 1) >> i) & 1 if "TDO" in f else 0
            cyc(int(i == n - 1), (f["TDI"] >> i) & 1, (f.get("TDO", 0) >> i) & 1, m)
        cyc(1); cyc(0)
    else:
        sys.exit("unsupported SVF statement: " + stmt)

print("step,TRST,TMS,TDI,TDO,MASK,Repeat_cyc")
for k, (trst, tms, _, tdo, mask, rep) in enumerate(rows):
    tdi = rows[k + 1][2] if k + 1 < len(rows) else 0
    print(f"{k},{trst},{tms},{tdi},{tdo},{mask},{rep}")
