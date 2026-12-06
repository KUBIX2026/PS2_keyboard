// Control del periferico. Los prefijos pertenecen al siguiente codigo recibido.
module controlPS2_FLUJO( clk, rst, rx_done, comp_err, is_f0, is_e0, valid_i,
                         comp_done, rst_dp, load_rx, set_f0, set_e0,
                         wr_out, count_done, clean );
  input clk, rst, rx_done, comp_err, is_f0, is_e0, valid_i, comp_done;
  output rst_dp, load_rx, wr_out, clean;
  output reg set_f0, set_e0, count_done;

  parameter START = 3'd0, RX = 3'd1, OUT_RX = 3'd2,
            ID_TRAMA = 3'd3, DONE = 3'd4, RESET = 3'd5;
  reg [2:0] state;

  // Capturar el byte en el mismo flanco que acepta rx_done.
  assign load_rx = (state == RX) && rx_done;
  assign rst_dp = rst || (state == START);
  assign clean = (state == RESET);
  // El registro NES se actualiza en el flanco que inicia la IRQ.
  assign wr_out = (state == OUT_RX);

  initial begin
    state = START;
    set_f0 = 0;
    set_e0 = 0;
    count_done = 0;
  end

  always @(posedge clk) begin
    set_f0 <= 0;
    set_e0 <= 0;
    if (rst) begin
      state <= START;
      count_done <= 0;
    end else begin
      case (state)
        START: state <= RESET;
        RX: if (rx_done) begin
          if (comp_err) state <= RESET;
          else state <= ID_TRAMA;
        end
        ID_TRAMA: begin
          if (is_f0 || is_e0) begin
            set_f0 <= is_f0;
            set_e0 <= is_e0;
            state <= RX;
          end else if (valid_i) begin
            state <= OUT_RX;
          end else state <= RESET;
        end
        OUT_RX: begin
          count_done <= 1;
          state <= DONE;
        end
        DONE: if (comp_done) begin
          count_done <= 0;
          state <= RESET;
        end
        RESET: state <= RX;
        default: begin
          state <= START;
          count_done <= 0;
        end
      endcase
    end
  end

`ifdef BENCH
  reg [8*40:1] state_name;
  always @(*) begin
    case (state)
      START: state_name = "START";
      RX: state_name = "RX";
      OUT_RX: state_name = "OUT_RX";
      ID_TRAMA: state_name = "ID_TRAMA";
      DONE: state_name = "DONE";
      RESET: state_name = "RESET";
      default: state_name = "?";
    endcase
  end
`endif
endmodule
