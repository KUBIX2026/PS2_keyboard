// Temporizador de trama. Cada iteracion de TIMEOUT consume un ciclo de clk.
module controlTIMEOUT_PS2( clk, rst, clk_ps2, comp11, rx_done, comp_tcount,
                           rst_t, dec_t, tout );
  input clk, rst, clk_ps2, comp11, rx_done, comp_tcount;
  output reg rst_t, dec_t, tout;

  parameter START = 2'd0, NEG_CLKPS2 = 2'd1, TIMEOUT = 2'd2, ST_ERROR = 2'd3;
  reg [1:0] state;

  initial begin
    state = START;
    rst_t = 1;
    dec_t = 0;
    tout = 0;
  end

  always @(posedge clk) begin
    if (rst) begin
      state <= START;
      rst_t <= 1;
      dec_t <= 0;
      tout <= 0;
    end else begin
      case (state)
        START: state <= NEG_CLKPS2;
        NEG_CLKPS2: if (!clk_ps2) begin
          state <= TIMEOUT;
          rst_t <= 0;
          dec_t <= 1;
        end
        TIMEOUT: if (rx_done || comp_tcount) begin
          rst_t <= 1;
          dec_t <= 0;
          if (rx_done) state <= NEG_CLKPS2;
          else begin
            tout <= 1;
            state <= ST_ERROR;
          end
        end
        ST_ERROR: if (comp11 && clk_ps2) begin
          tout <= 0;
          state <= NEG_CLKPS2;
        end
        default: begin
          state <= START;
          rst_t <= 1;
          dec_t <= 0;
          tout <= 0;
        end
      endcase
    end
  end

`ifdef BENCH
  reg [8*40:1] state_name;
  always @(*) begin
    case (state)
      START: state_name = "START";
      NEG_CLKPS2: state_name = "NEG_CLKPS2";
      TIMEOUT: state_name = "TIMEOUT";
      ST_ERROR: state_name = "ST_ERROR";
    endcase
  end
`endif
endmodule
