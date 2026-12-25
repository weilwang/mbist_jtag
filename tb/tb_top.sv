`timescale 1ns/1ps
// Compile with UVM (default). Use +define+NO_UVM for simulators without UVM.
`ifndef NO_UVM
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  `define TB_ERROR(MSG) `uvm_error("TB_TOP", MSG)
  `define TB_FATAL(MSG) `uvm_fatal("TB_TOP", MSG)
`else
  `define TB_ERROR(MSG) $display("UVM_ERROR(emulated) @ %0t: %s", $time, MSG)
  `define TB_FATAL(MSG) begin $display("UVM_FATAL(emulated): %s", MSG); $finish; end
`endif

module tb_top;
  logic tck = 1'b0;
  logic trst = 1'b0;          // active low: starts asserted
  logic tms = 1'b1;
  logic tdi = 1'b0;
  logic func_clk = 1'b0;
  logic func_rstn = 1'b0;
  wire  tdo, tdo_oe;
  wire [31:0] sp_dout, dp_dout;

  real    tck_period  = 100.0;  // ns
  real    func_period = 1.0;    // ns
  real    fraction    = 0.1;    // of TCK period
  string  csv_file    = "test_sequence.csv";
  int     err_cnt = 0, chk_cnt = 0;

  top dut (
    .tck, .trst, .tms, .tdi, .tdo, .tdo_oe,
    .func_clk, .func_rstn,
    .sp_ce(1'b0), .sp_we(1'b0), .sp_addr(8'h0), .sp_din(32'h0), .sp_dout,
    .dp_wen(1'b0), .dp_waddr(8'h0), .dp_din(32'h0),
    .dp_ren(1'b0), .dp_raddr(8'h0), .dp_dout);

  // ---------------- plusargs, clocks, dump ----------------
  initial begin
    if (!$value$plusargs("TCK_PERIOD=%f",  tck_period))  tck_period  = 100.0;
    if (!$value$plusargs("FUNC_PERIOD=%f", func_period)) func_period = 1.0;
    if (!$value$plusargs("FRACTION=%f",    fraction))    fraction    = 0.1;
    if (!$value$plusargs("CSV=%s",         csv_file))    csv_file    = "test_sequence.csv";
    if (tck_period <= 0 || func_period <= 0 || fraction <= 0 || fraction >= 0.5)
      `TB_FATAL("periods must be > 0 and FRACTION must be in (0, 0.5)");
    $display("TCK_PERIOD=%0.3f FUNC_PERIOD=%0.3f FRACTION=%0.3f CSV=%s",
             tck_period, func_period, fraction, csv_file);
    fork
      forever #(tck_period/2.0)  tck      = ~tck;
      forever #(func_period/2.0) func_clk = ~func_clk;
    join
  end

  initial begin
    $dumpfile("tb_top.vcd");
    $dumpvars(0, tb_top);
  end

  initial begin
    repeat (4) @(posedge func_clk);
    @(negedge func_clk) func_rstn = 1'b1;
  end

  // Optional negative test: +INJECT_SP / +INJECT_DP force one cell bit to 0
  initial if ($test$plusargs("INJECT_SP"))
    forever @(negedge func_clk) dut.u_sram1p.mem[5][3] = 1'b0;
  initial if ($test$plusargs("INJECT_DP"))
    forever @(negedge func_clk) dut.u_sram2p.mem[9][7] = 1'b0;

  // ---------------- CSV driver / checker ----------------
  initial begin : driver
    int    fd, n, line_no;
    int    step, v_trst, v_tms, v_tdi, v_tdo, v_mask, v_rep;
    reg [8*256-1:0] line;

    #0.001;  // let plusargs be parsed first
    fd = $fopen(csv_file, "r");
    if (fd == 0) `TB_FATAL({"cannot open ", csv_file});
    n = $fgets(line, fd);      // skip header row
    line_no = 1;

    // (no break/continue, so that Icarus can compile it too)
    @(negedge tck);
    while ($fgets(line, fd) != 0) begin
      line_no++;
      n = $sscanf(line, "%d,%d,%d,%d,%d,%d,%d",
                  step, v_trst, v_tms, v_tdi, v_tdo, v_mask, v_rep);
      if (n != 7) begin
        if (n > 0) `TB_ERROR($sformatf("bad CSV line %0d", line_no));
      end else begin
        #(tck_period * fraction);
        trst = v_trst[0];
        tms  = v_tms[0];
        if (v_mask != 0) begin
          chk_cnt++;
          if (tdo !== v_tdo[0]) begin
            err_cnt++;
            `TB_ERROR($sformatf("TDO mismatch: step %0d (line %0d) expected %0b got %b",
                                step, line_no, v_tdo[0], tdo));
          end
        end

        @(posedge tck);
        #(tck_period * fraction);
        tdi = v_tdi[0];

        repeat (v_rep > 1 ? v_rep - 1 : 0) @(negedge tck);
      end
      @(negedge tck);
    end

    $fclose(fd);
    repeat (5) @(posedge tck);
    if (chk_cnt == 0) `TB_ERROR("no TDO comparisons were made");
    $display("==== checks=%0d mismatches=%0d : %s ====", chk_cnt, err_cnt,
             (err_cnt == 0 && chk_cnt != 0) ? "TEST PASSED" : "TEST FAILED");
    $finish;
  end
endmodule
