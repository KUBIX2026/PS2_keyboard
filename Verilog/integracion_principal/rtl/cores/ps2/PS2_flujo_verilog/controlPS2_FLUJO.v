// Control del periferico. Los prefijos pertenecen al siguiente codigo recibido.
module controlPS2_FLUJO( clk, rst, rx_done, comp_err, is_f0, is_e0, valid_i,
                         comp_done, rst_dp, load_rx, set_f0, set_e0,
                         wr_out, irq, clean, wait_idle, idle, duplicate_make, repeat_irq );
  input clk, rst, rx_done, comp_err, is_f0, is_e0, valid_i, comp_done;
  input idle, duplicate_make, repeat_irq;
  output wait_idle;
  output rst_dp, load_rx, wr_out, clean;
  output reg set_f0, set_e0, irq;

  parameter START = 3'd0, RX = 3'd1, OUT_RX = 3'd2,
            ID_TRAMA = 3'd3, DONE = 3'd4, RESET = 3'd5, WAIT_IDLE = 3'd6;
  reg [2:0] state;

  // Capturar el byte en el mismo flanco que acepta rx_done.
  assign load_rx = (state == RX) && rx_done;
  assign rst_dp = rst || (state == START);
  assign wait_idle = (state == WAIT_IDLE);
  assign clean = (state == RESET);
  // El registro NES se actualiza en el flanco que inicia la IRQ.
  assign wr_out = (state == OUT_RX) && !repeat_irq;

  initial begin
    state = START;
    set_f0 = 0;
    set_e0 = 0;
    irq = 0;
  end

  always @(posedge clk) begin
    set_f0 <= 0;
    set_e0 <= 0;
    if (rst) begin
      state <= START;
      irq <= 0;
    end else begin
      case (state)
        START: state <= RESET;
        RX: if (rx_done) begin
          if (comp_err) state <= WAIT_IDLE;
          else state <= ID_TRAMA;
        end
        ID_TRAMA: begin
          if (is_f0 || is_e0) begin
            set_f0 <= is_f0;
            set_e0 <= is_e0;
            state <= RX;
          end else if (valid_i && !duplicate_make) begin
            state <= OUT_RX;
          end else state <= RESET;
        end
        OUT_RX: if (!repeat_irq) begin
          irq <= 1;
          state <= DONE;
        end
        DONE: if (comp_done) begin
          irq <= 0;
          state <= RESET;
        end
        WAIT_IDLE: if (idle) state <= RESET;
        RESET: state <= RX;
        default: begin
          state <= START;
          irq <= 0;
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
      WAIT_IDLE: state_name = "WAIT_IDLE";
      RESET: state_name = "RESET";
      default: state_name = "?";
    endcase
  end
`endif
endmodule
