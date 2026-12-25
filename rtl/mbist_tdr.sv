// 4-bit MBIST TDR, shifted LSB first: {pass, done, start, bisten}
// bisten/start are read/write, done/pass are read-only.
module mbist_tdr (
  input  logic tck, trst, tdi,
  input  logic sel, tlr, capture_dr, shift_dr, update_dr,
  output logic tdo,
  output logic bisten, start,
  input  logic done, pass              // async (func_clk domain)
);
  logic [3:0] sh;
  logic [1:0] done_s, pass_s;

  always_ff @(posedge tck or negedge trst)
    if (!trst) begin
      done_s <= '0; pass_s <= '0; sh <= '0;
    end else begin
      done_s <= {done_s[0], done};
      pass_s <= {pass_s[0], pass};
      if (sel && capture_dr)    sh <= {pass_s[1], done_s[1], start, bisten};
      else if (sel && shift_dr) sh <= {tdi, sh[3:1]};
    end

  always_ff @(negedge tck or negedge trst)
    if (!trst)                 {start, bisten} <= 2'b00;
    else if (tlr)              {start, bisten} <= 2'b00;
    else if (sel && update_dr) {start, bisten} <= sh[1:0];

  assign tdo = sh[0];
endmodule
