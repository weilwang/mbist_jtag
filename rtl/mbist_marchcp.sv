// At-speed March C+ (14N): one memory operation every clk cycle, no idle cycles.
//   M0 any (w0)          M1 up (r0,w1,r1)     M2 up (r1,w0,r0)
//   M3 down (r0,w1,r1)   M4 down (r1,w0,r0)   M5 any (r0)
// bisten/start come from the TCK domain and are synchronized here.
module mbist_marchcp #(parameter AW = 8, DW = 32) (
  input  logic          clk,
  input  logic          rstn,
  input  logic          bisten,      // async
  input  logic          start,       // async, rising edge launches a run
  output logic          bist_mode,   // synchronized bisten: memory mux select
  output logic          re,
  output logic          we,
  output logic [AW-1:0] addr,
  output logic [DW-1:0] wdata,
  input  logic [DW-1:0] rdata,       // valid one cycle after re
  output logic          done,
  output logic          pass
);
  typedef enum logic [1:0] {IDLE, RUN, DRAIN, DONE} state_t;
  state_t state;

  logic [1:0] en_sync, st_sync;
  logic       go_d;
  wire        go = en_sync[1] & st_sync[1];

  logic [2:0] elem;
  logic [1:0] op;

  wire single  = (elem == 3'd0) || (elem == 3'd5);
  wire down    = (elem == 3'd3) || (elem == 3'd4);
  wire last_op = single ? 1'b1 : (op == 2'd2);
  wire last_ad = down ? (addr == '0) : (&addr);
  wire is_read = (elem == 3'd5) || ((elem != 3'd0) && (op != 2'd1));
  // data background of the current operation
  wire dbit    = single                        ? 1'b0 :
                 (elem == 3'd1 || elem == 3'd3) ? (op != 2'd0) :
                                                  (op == 2'd0);

  assign bist_mode = en_sync[1];
  assign re        = (state == RUN) &&  is_read;
  assign we        = (state == RUN) && !is_read;
  assign wdata     = {DW{dbit}};

  logic cmp_vld, cmp_bit, fail;

  always_ff @(posedge clk or negedge rstn) begin
    if (!rstn) begin
      en_sync <= '0; st_sync <= '0; go_d <= 1'b0;
      state <= IDLE; elem <= '0; op <= '0; addr <= '0;
      cmp_vld <= 1'b0; cmp_bit <= 1'b0; fail <= 1'b0;
    end else begin
      en_sync <= {en_sync[0], bisten};
      st_sync <= {st_sync[0], start};
      go_d    <= go;

      // read compare pipeline
      cmp_vld <= re;
      cmp_bit <= dbit;
      if (cmp_vld) fail <= fail | (rdata != {DW{cmp_bit}});

      if (!en_sync[1]) begin
        state <= IDLE; cmp_vld <= 1'b0; fail <= 1'b0;
      end else if (go && !go_d && (state == IDLE || state == DONE)) begin
        state <= RUN; elem <= '0; op <= '0; addr <= '0; fail <= 1'b0;
      end else if (state == RUN) begin
        if (!last_op) op <= op + 2'd1;
        else begin
          op <= '0;
          if (!last_ad) addr <= down ? addr - 1'b1 : addr + 1'b1;
          else if (elem == 3'd5) state <= DRAIN;
          else begin
            elem <= elem + 3'd1;
            // start address of next element: M3, M4 run downward
            addr <= (elem == 3'd2 || elem == 3'd3) ? {AW{1'b1}} : {AW{1'b0}};
          end
        end
      end else if (state == DRAIN) begin
        state <= DONE;
      end
    end
  end

  assign done = (state == DONE);
  assign pass = (state == DONE) && !fail;
endmodule
