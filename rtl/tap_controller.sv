// IEEE 1149.1 TAP. trst is ACTIVE LOW, asynchronous.
module tap_controller #(parameter logic [31:0] IDCODE_VAL = 32'h1C4B_0A4D) (
  input  logic tck, trst, tms, tdi,
  output logic tdo,
  output logic tdo_oe,
  // to user TDRs
  output logic tlr, capture_dr, shift_dr, update_dr,
  output logic sel_mbist_sp, sel_mbist_dp,
  input  logic tdo_mbist_sp, tdo_mbist_dp
);
  localparam logic [3:0] I_IDCODE   = 4'b0001,
                         I_MBIST_SP = 4'b0010,
                         I_MBIST_DP = 4'b0011,
                         I_BYPASS   = 4'b1111;   // unused codes also bypass

  localparam logic [3:0]
    TLR    = 4'd0,  RTI    = 4'd1,  SEL_DR = 4'd2,  CAP_DR = 4'd3,
    SH_DR  = 4'd4,  EX1_DR = 4'd5,  PA_DR  = 4'd6,  EX2_DR = 4'd7,
    UP_DR  = 4'd8,  SEL_IR = 4'd9,  CAP_IR = 4'd10, SH_IR  = 4'd11,
    EX1_IR = 4'd12, PA_IR  = 4'd13, EX2_IR = 4'd14, UP_IR  = 4'd15;
  logic [3:0] state, nxt;

  always_comb begin
    case (state)
      TLR:    nxt = tms ? TLR    : RTI;
      RTI:    nxt = tms ? SEL_DR : RTI;
      SEL_DR: nxt = tms ? SEL_IR : CAP_DR;
      CAP_DR: nxt = tms ? EX1_DR : SH_DR;
      SH_DR:  nxt = tms ? EX1_DR : SH_DR;
      EX1_DR: nxt = tms ? UP_DR  : PA_DR;
      PA_DR:  nxt = tms ? EX2_DR : PA_DR;
      EX2_DR: nxt = tms ? UP_DR  : SH_DR;
      UP_DR:  nxt = tms ? SEL_DR : RTI;
      SEL_IR: nxt = tms ? TLR    : CAP_IR;
      CAP_IR: nxt = tms ? EX1_IR : SH_IR;
      SH_IR:  nxt = tms ? EX1_IR : SH_IR;
      EX1_IR: nxt = tms ? UP_IR  : PA_IR;
      PA_IR:  nxt = tms ? EX2_IR : PA_IR;
      EX2_IR: nxt = tms ? UP_IR  : SH_IR;
      UP_IR:  nxt = tms ? SEL_DR : RTI;
      default: nxt = TLR;
    endcase
  end

  always_ff @(posedge tck or negedge trst)
    if (!trst) state <= TLR;
    else       state <= nxt;

  assign tlr        = (state == TLR);
  assign capture_dr = (state == CAP_DR);
  assign shift_dr   = (state == SH_DR);
  assign update_dr  = (state == UP_DR);

  // Instruction register
  logic [3:0] ir_shift, ir;
  always_ff @(posedge tck or negedge trst)
    if (!trst)                ir_shift <= 4'b0101;
    else if (state == CAP_IR) ir_shift <= 4'b0101;
    else if (state == SH_IR)  ir_shift <= {tdi, ir_shift[3:1]};

  always_ff @(negedge tck or negedge trst)
    if (!trst)               ir <= I_IDCODE;
    else if (state == TLR)   ir <= I_IDCODE;
    else if (state == UP_IR) ir <= ir_shift;

  assign sel_mbist_sp = (ir == I_MBIST_SP);
  assign sel_mbist_dp = (ir == I_MBIST_DP);
  wire   sel_idcode   = (ir == I_IDCODE);

  // IDCODE and BYPASS data registers
  logic [31:0] id_shift;
  logic        bypass;
  always_ff @(posedge tck or negedge trst)
    if (!trst) begin
      id_shift <= IDCODE_VAL; bypass <= 1'b0;
    end else if (state == CAP_DR) begin
      id_shift <= IDCODE_VAL; bypass <= 1'b0;
    end else if (state == SH_DR) begin
      id_shift <= {tdi, id_shift[31:1]}; bypass <= tdi;
    end

  wire dr_out = sel_idcode   ? id_shift[0]  :
                sel_mbist_sp ? tdo_mbist_sp :
                sel_mbist_dp ? tdo_mbist_dp : bypass;

  // TDO changes on the falling edge
  always_ff @(negedge tck or negedge trst)
    if (!trst) begin
      tdo <= 1'b0; tdo_oe <= 1'b0;
    end else begin
      tdo    <= (state == SH_IR) ? ir_shift[0] : (state == SH_DR) ? dr_out : 1'b0;
      tdo_oe <= (state == SH_IR) || (state == SH_DR);
    end
endmodule
