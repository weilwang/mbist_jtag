module top #(parameter SP_AW = 8, SP_DW = 32, DP_AW = 8, DP_DW = 32) (
  // JTAG (trst is active low)
  input  logic             tck, trst, tms, tdi,
  output logic             tdo, tdo_oe,
  // functional clock / reset (func_rstn active low)
  input  logic             func_clk, func_rstn,
  // functional port: 1-port SRAM
  input  logic             sp_ce, sp_we,
  input  logic [SP_AW-1:0] sp_addr,
  input  logic [SP_DW-1:0] sp_din,
  output logic [SP_DW-1:0] sp_dout,
  // functional ports: 2-port SRAM
  input  logic             dp_wen,
  input  logic [DP_AW-1:0] dp_waddr,
  input  logic [DP_DW-1:0] dp_din,
  input  logic             dp_ren,
  input  logic [DP_AW-1:0] dp_raddr,
  output logic [DP_DW-1:0] dp_dout
);
  logic tlr, capture_dr, shift_dr, update_dr, sel_sp, sel_dp, tdo_sp, tdo_dp;
  logic sp_bisten, sp_start, sp_done, sp_pass;
  logic dp_bisten, dp_start, dp_done, dp_pass;

  tap_controller u_tap (
    .tck, .trst, .tms, .tdi, .tdo, .tdo_oe,
    .tlr, .capture_dr, .shift_dr, .update_dr,
    .sel_mbist_sp(sel_sp), .sel_mbist_dp(sel_dp),
    .tdo_mbist_sp(tdo_sp), .tdo_mbist_dp(tdo_dp));

  mbist_tdr u_tdr_sp (
    .tck, .trst, .tdi, .sel(sel_sp), .tlr, .capture_dr, .shift_dr, .update_dr,
    .tdo(tdo_sp), .bisten(sp_bisten), .start(sp_start), .done(sp_done), .pass(sp_pass));

  mbist_tdr u_tdr_dp (
    .tck, .trst, .tdi, .sel(sel_dp), .tlr, .capture_dr, .shift_dr, .update_dr,
    .tdo(tdo_dp), .bisten(dp_bisten), .start(dp_start), .done(dp_done), .pass(dp_pass));

  // ---------------- 1-port SRAM + MBIST ----------------
  logic             b1_mode, b1_re, b1_we;
  logic [SP_AW-1:0] b1_addr;
  logic [SP_DW-1:0] b1_wdata;

  mbist_marchcp #(.AW(SP_AW), .DW(SP_DW)) u_bist_sp (
    .clk(func_clk), .rstn(func_rstn), .bisten(sp_bisten), .start(sp_start),
    .bist_mode(b1_mode), .re(b1_re), .we(b1_we), .addr(b1_addr),
    .wdata(b1_wdata), .rdata(sp_dout), .done(sp_done), .pass(sp_pass));

  sram_1p #(.AW(SP_AW), .DW(SP_DW)) u_sram1p (
    .clk (func_clk),
    .ce  (b1_mode ? (b1_re | b1_we) : sp_ce),
    .we  (b1_mode ? b1_we           : sp_we),
    .addr(b1_mode ? b1_addr         : sp_addr),
    .din (b1_mode ? b1_wdata        : sp_din),
    .dout(sp_dout));

  // ---------------- 2-port SRAM + MBIST ----------------
  logic             b2_mode, b2_re, b2_we;
  logic [DP_AW-1:0] b2_addr;
  logic [DP_DW-1:0] b2_wdata;

  mbist_marchcp #(.AW(DP_AW), .DW(DP_DW)) u_bist_dp (
    .clk(func_clk), .rstn(func_rstn), .bisten(dp_bisten), .start(dp_start),
    .bist_mode(b2_mode), .re(b2_re), .we(b2_we), .addr(b2_addr),
    .wdata(b2_wdata), .rdata(dp_dout), .done(dp_done), .pass(dp_pass));

  sram_2p #(.AW(DP_AW), .DW(DP_DW)) u_sram2p (
    .wclk (func_clk),
    .wen  (b2_mode ? b2_we    : dp_wen),
    .waddr(b2_mode ? b2_addr  : dp_waddr),
    .din  (b2_mode ? b2_wdata : dp_din),
    .rclk (func_clk),
    .ren  (b2_mode ? b2_re    : dp_ren),
    .raddr(b2_mode ? b2_addr  : dp_raddr),
    .dout (dp_dout));
endmodule
