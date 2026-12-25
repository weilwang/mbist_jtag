SRC  = ../rtl/sram_models.sv ../rtl/mbist_marchcp.sv ../rtl/tap_controller.sv \
       ../rtl/mbist_tdr.sv ../rtl/top.sv ../tb/tb_top.sv
ARGS ?=

vcs:      ## UVM flow
	vcs -full64 -sverilog -ntb_opts uvm-1.2 -timescale=1ns/1ps -debug_access+all $(SRC) -o simv
	./simv $(ARGS)

xrun:     ## UVM flow
	xrun -sv -uvm -timescale 1ns/1ps -access +rwc $(SRC) $(ARGS)

iverilog: ## no UVM
	iverilog -g2012 -DNO_UVM -o tb.vvp $(SRC)
	vvp tb.vvp $(ARGS)

csv:
	python3 ../scripts/gen_csv.py test_sequence.csv
