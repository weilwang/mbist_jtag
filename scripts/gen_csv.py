#!/usr/bin/env python3
"""Generate test_sequence.csv. Usage: gen_csv.py [out.csv] [bist_wait_tck]

Timing used by the testbench: a row's TMS is applied after the falling edge and
sampled by the next rising edge; its TDI is applied AFTER that rising edge, so it
is sampled one rising edge later. Hence TDI is written one row early.
TDO/MASK refer to the same row.
"""
import sys

IDCODE = 0x1C4B0A4D
out = sys.argv[1] if len(sys.argv) > 1 else "test_sequence.csv"
WAIT = int(sys.argv[2]) if len(sys.argv) > 2 else 500
rows = []  # [trst, tms, tdi_at_this_cycle, tdo, mask, repeat]

def cyc(tms, tdi=0, tdo=0, mask=0, rep=1, trst=1):
    rows.append([trst, tms, tdi, tdo, mask, rep])

def scan(ir, nbits, wdata, expect):
    cyc(1)                      # Select-DR
    if ir: cyc(1)               # Select-IR
    cyc(0); cyc(0)              # Capture, -> Shift
    for i in range(nbits):
        cyc(int(i == nbits - 1), (wdata >> i) & 1,
            0 if expect is None else (expect >> i) & 1, int(expect is not None))
    cyc(1); cyc(0)              # Update, -> Run-Test/Idle

def load_ir(code):   scan(True, 4, code, 0b0101)
def dr(n, w, e):     scan(False, n, w, e)

# reset
cyc(1, trst=0, rep=3); cyc(1, rep=5); cyc(0, rep=2)
dr(32, 0, IDCODE)                       # IDCODE is selected after reset
load_ir(0b0001); dr(32, 0, IDCODE)
load_ir(0b1111); dr(8, 0xA5, (0xA5 << 1) & 0xFF)   # BYPASS: 1-bit delay

for instr in (0b0010, 0b0011):          # MBIST_SP, MBIST_DP
    load_ir(instr)
    dr(4, 0b0001, 0b0000)               # bisten=1
    dr(4, 0b0011, 0b0001)               # start=1
    cyc(0, rep=WAIT)                    # March C+ runs at func_clk speed
    dr(4, 0b0011, 0b1111)               # pass, done, start, bisten
    dr(4, 0b0000, 0b1111)               # leave BIST mode
    cyc(0, rep=5)
    dr(4, 0b0000, 0b0000)               # status cleared

cyc(1, rep=6); cyc(0)                   # TMS reset -> IDCODE again
dr(32, 0, IDCODE)

with open(out, "w") as f:
    f.write("step,TRST,TMS,TDI,TDO,MASK,Repeat_cyc\n")
    for k, (trst, tms, _, tdo, mask, rep) in enumerate(rows):
        tdi = rows[k + 1][2] if k + 1 < len(rows) else 0
        f.write(f"{k},{trst},{tms},{tdi},{tdo},{mask},{rep}\n")
print(f"{out}: {len(rows)} rows")
