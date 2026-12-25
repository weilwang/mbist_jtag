# MBIST (March C+) with JTAG TAP

Run: `cd sim && make vcs` (or `make xrun`, or `make iverilog` without UVM).
Plusargs: +TCK_PERIOD=100 +FUNC_PERIOD=1 +FRACTION=0.1 +CSV=test_sequence.csv
Negative test: +INJECT_SP +INJECT_DP. Waveform: tb_top.vcd

## March C+ (14N)
any(w0); up(r0,w1,r1); up(r1,w0,r0); down(r0,w1,r1); down(r1,w0,r0); any(r0)

## JTAG (IR = 4 bits, shifted LSB first, capture value 0101)
0001 IDCODE (reset default, 0x1C4B0A4D) | 0010 MBIST_SP | 0011 MBIST_DP | 1111/others BYPASS
MBIST TDR (4 bits): [0] bisten (RW), [1] start (RW, rising edge), [2] done (RO), [3] pass (RO)

## CSV timing
TMS is applied after the TCK falling edge. TDI is applied after the following rising
edge, so it is sampled one rising edge later: TDI is written one row ahead of its TMS.
TDO is compared in the same row, before that row's rising edge.

## Scope
Solid 0/1 data background only. The 2-port SRAM is 1W+1R; March C+ runs through both
ports but does not stress simultaneous inter-port access. SRAMs are behavioral models.
If FUNC_PERIOD is large, lengthen the idle wait: gen_csv.py test_sequence.csv <tck_cycles>.
