//============================================================================
// controlTIMEOUT_PS2 : control del WATCHDOG POR BIT (FSM paralela a RX_PS2).
//
// Mide el tiempo entre dos flancos consecutivos de CLK_PS2 mientras hay una
// trama en curso (comp11 = 0). Cada flanco recarga el contador (rst_t); si el
// contador llega a 0 antes del siguiente flanco, un bit tardo demasiado:
// tout = 1 y el RX aborta la trama en ese mismo instante.
//
//   ESPERA   : sin trama (comp11 = 1). Contador recargado, no cuenta.
//   BAJO     : trama en curso, CLK en bajo. Cuenta hasta el flanco de subida.
//   ALTO     : trama en curso, CLK en alto. Cuenta hasta el flanco de bajada.
//   ST_ERROR : se agoto el tiempo (tout = 1). Espera a que el RX limpie la
//              trama (comp11 = 1) y vuelve a ESPERA.
//
// Todos los caminos terminan en comp11 = 1 (el RX limpia el datapath al
// abortar y al volver a START), por lo que esta FSM no se puede quedar
// bloqueada ni depende de que el RX "vea" el tout.
//============================================================================
module controlTIMEOUT_PS2( clk, rst, clk_ps2, comp11, comp_tcount,
                           rst_t, dec_t, tout );
  input  clk, rst, clk_ps2, comp11, comp_tcount;
  output reg rst_t, dec_t, tout;

  parameter ESPERA = 2'd0, BAJO = 2'd1, ALTO = 2'd2, ST_ERROR = 2'd3;
  reg [1:0] state;

  initial begin
    state = ESPERA;
    rst_t = 1;
    dec_t = 0;
    tout  = 0;
  end

  always @(posedge clk) begin
    if (rst) begin
      state <= ESPERA;
      rst_t <= 1;
      dec_t <= 0;
      tout  <= 0;
    end else begin
      case (state)

        ESPERA: begin
          tout  <= 0;
          rst_t <= 1;
          dec_t <= 0;
          if (!comp11) begin               // llego el primer bit de la trama
            rst_t <= 0;
            dec_t <= 1;
            state <= clk_ps2 ? ALTO : BAJO;
          end
        end

        BAJO: begin
          tout  <= 0;
          rst_t <= 0;
          dec_t <= 1;
          if (comp11) begin                // trama terminada o abortada
            rst_t <= 1;
            dec_t <= 0;
            state <= ESPERA;
          end else if (clk_ps2) begin      // flanco de subida: bit a tiempo
            rst_t <= 1;                    // recarga el contador
            state <= ALTO;
          end else if (comp_tcount) begin  // CLK en bajo demasiado tiempo
            tout  <= 1;
            dec_t <= 0;
            state <= ST_ERROR;
          end
        end

        ALTO: begin
          tout  <= 0;
          rst_t <= 0;
          dec_t <= 1;
          if (comp11) begin
            rst_t <= 1;
            dec_t <= 0;
            state <= ESPERA;
          end else if (!clk_ps2) begin     // flanco de bajada: bit a tiempo
            rst_t <= 1;
            state <= BAJO;
          end else if (comp_tcount) begin  // CLK en alto demasiado tiempo
            tout  <= 1;
            dec_t <= 0;
            state <= ST_ERROR;
          end
        end

        ST_ERROR: begin
          rst_t <= 1;
          dec_t <= 0;
          if (comp11) begin                // el RX ya limpio la trama
            tout  <= 0;
            state <= ESPERA;
          end
        end

        default: begin
          state <= ESPERA;
          rst_t <= 1;
          dec_t <= 0;
          tout  <= 0;
        end
      endcase
    end
  end

`ifdef BENCH
  reg [8*40:1] state_name;
  always @(*) begin
    case (state)
      ESPERA:   state_name = "ESPERA";
      BAJO:     state_name = "BAJO";
      ALTO:     state_name = "ALTO";
      ST_ERROR: state_name = "ST_ERROR";
    endcase
  end
`endif
endmodule
