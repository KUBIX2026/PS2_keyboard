// Control RX (segun diagrama): entradas DATA_PS2, CLK_PS2, OK_2, OK_1.
// Salidas del bloque: RST (rst_dp), DEC_SH, ERROR.
// La captura del dato (load) y el pulso de fin (done) los deriva el datapath
// a partir del estado, no son salidas de este bloque.
module controlRX_PS2( clk , rst , data_ps2 , clk_ps2 , ok_1 , ok_2 , rst_dp , dec_sh , error , state );

 input clk;
 input rst;
 input data_ps2;
 input clk_ps2;
 input ok_1;
 input ok_2;

 output reg rst_dp;
 output reg dec_sh;
 output reg error;

 parameter START     = 3'b000;
 parameter NEG_CLK   = 3'b001;
 parameter DEC_SH    = 3'b010;
 parameter POS_CLK   = 3'b011;
 parameter COMP_BITC = 3'b100;
 parameter COMP_PAR  = 3'b101;
 parameter ST_ERROR  = 3'b110;
 parameter DONE      = 3'b111;

 // El estado se expone para que el datapath derive load y done.
 output reg [2:0] state;

 initial begin
  rst_dp = 0;
  dec_sh = 0;
  error  = 0;
  state  = 0;
 end

always @(posedge clk) begin
    if (rst) begin
      state  <= START;
      rst_dp <= 0;
      dec_sh <= 0;
      error  <= 0;
    end else begin
    case(state)

      START:begin
        rst_dp <= 1;
        dec_sh <= 0;
        error  <= 0;
        state  <= NEG_CLK;
      end

      NEG_CLK: begin
        rst_dp <= 0;
        dec_sh <= 0;
        error  <= 0;
        if(clk_ps2)
          state <= NEG_CLK;
        else
          state <= DEC_SH;
      end

      DEC_SH: begin
        rst_dp <= 0;
        dec_sh <= 1;
        error  <= 0;
        state  <= POS_CLK;
      end

      POS_CLK: begin
        rst_dp <= 0;
        dec_sh <= 0;
        error  <= 0;
        if(clk_ps2)
          state <= COMP_BITC;
        else
          state <= POS_CLK;
      end

      COMP_BITC: begin
        rst_dp <= 0;
        dec_sh <= 0;
        error  <= 0;
        if(ok_1)
          state <= COMP_PAR;
        else
          state <= NEG_CLK;
      end

      COMP_PAR: begin
        rst_dp <= 0;
        dec_sh <= 0;
        // OK_2 = 1 -> trama valida -> DONE; OK_2 = 0 -> ST_ERROR
        if(ok_2) begin
          error <= 0;
          state <= DONE;
        end else begin
          error <= 1;
          state <= ST_ERROR;
        end
      end

      ST_ERROR: begin
        rst_dp <= 0;
        dec_sh <= 0;
        error  <= 1;       // mantiene el error marcado en COMP_PAR
        state  <= DONE;
      end

      DONE:begin
        rst_dp <= 0;
        dec_sh <= 0;
        state  <= START;
      end

     default: state <= START;
   endcase
  end
end




`ifdef BENCH
reg [8*40:1] state_name;
always @(*) begin
  case(state)
    START     : state_name = "START";
    NEG_CLK   : state_name = "NEG_CLK";
    DEC_SH    : state_name = "DEC_SH";
    POS_CLK   : state_name = "POS_CLK";
    COMP_BITC : state_name = "COMP_BITC";
    COMP_PAR  : state_name = "COMP_PAR";
    ST_ERROR  : state_name = "ST_ERROR";
    DONE      : state_name = "DONE";
  endcase
end
`endif



endmodule
