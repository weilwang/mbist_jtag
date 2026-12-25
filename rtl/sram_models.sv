// Behavioral synchronous SRAMs (replace with foundry macros for implementation)
module sram_1p #(parameter AW = 8, DW = 32) (
  input  logic          clk, ce, we,
  input  logic [AW-1:0] addr,
  input  logic [DW-1:0] din,
  output logic [DW-1:0] dout
);
  logic [DW-1:0] mem [0:(1<<AW)-1];
  always_ff @(posedge clk)
    if (ce) begin
      if (we) mem[addr] <= din;
      else    dout      <= mem[addr];
    end
endmodule

// 2-port (1 write port + 1 read port)
module sram_2p #(parameter AW = 8, DW = 32) (
  input  logic          wclk, wen,
  input  logic [AW-1:0] waddr,
  input  logic [DW-1:0] din,
  input  logic          rclk, ren,
  input  logic [AW-1:0] raddr,
  output logic [DW-1:0] dout
);
  logic [DW-1:0] mem [0:(1<<AW)-1];
  always_ff @(posedge wclk) if (wen) mem[waddr] <= din;
  always_ff @(posedge rclk) if (ren) dout <= mem[raddr];
endmodule
