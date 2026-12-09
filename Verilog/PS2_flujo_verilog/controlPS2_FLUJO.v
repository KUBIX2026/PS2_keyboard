// Control del flujo final PS/2. Todos los estados usan clk del sistema.
module controlPS2_FLUJO(
  input  clk,
  input  rst,
  input  rx_done,
  input  comp_err,
  input  is_f0,
  input  is_e0,
  input  idx_valid,
  input  valid_i,
  input  rx_complete,   // "done" del sistema (del COMP_DONE del datapath)
  input  idle,          // WAIT_IDLE: 1 cuando la linea lleva ~100us en reposo

  output rst_dp,
  output load_rx,
  output load_i,
  output salida_start,
  output count_done,
  output clear_done
);

  localparam START      = 3'd0;
  localparam RX         = 3'd1;
  localparam COMP_ERR   = 3'd2;
  localparam ID_TRAMA   = 3'd3;
  localparam VALID_i    = 3'd4;
  localparam SALIDA_NES = 3'd5;
  localparam DONE       = 3'd6;
  localparam WAIT_IDLE  = 3'd7;   // espera el hueco de reposo tras un error

  reg [2:0] state;

  assign rst_dp       = rst || (state == START);
  assign load_rx      = (state == RX) && rx_done;
  assign load_i       = (state == ID_TRAMA);
  // En ID_TRAMA se guarda el prefijo F0/E0 o se limpia tras un codigo
  // desconocido. Solo SALIDA_NES actualiza el bit de un boton.
  assign salida_start = ((state == ID_TRAMA) && !idx_valid) || (state == SALIDA_NES);
  assign count_done   = (state == DONE) && !rx_complete;
  assign clear_done   = (state == DONE) && rx_complete;

  always @(posedge clk) begin
    if (rst) begin
      state <= START;
    end else begin
      case (state)
        START:      state <= RX;
        RX:         if (rx_done) state <= COMP_ERR;
        // Trama con error -> espera el hueco de reposo (WAIT_IDLE) antes de
        // reintentar, para no reenganchar a mitad de la siguiente trama.
        COMP_ERR:   if (comp_err) state <= WAIT_IDLE;
                    else          state <= ID_TRAMA;
        ID_TRAMA:   if (is_f0 || is_e0) state <= RX;   // prefijo (F0/E0) -> RX
                    else                state <= VALID_i;
        VALID_i:    if (valid_i) state <= SALIDA_NES;
                    else         state <= RX;
        SALIDA_NES: state <= DONE;
        DONE:       if (rx_complete) state <= VALID_i;
        // WAIT_IDLE: espera a que la linea lleve ~100us en reposo (idle=1)
        // y recien entonces reinicia el protocolo (START da rst_dp).
        WAIT_IDLE:  if (idle) state <= START;
        default:    state <= START;
      endcase
    end
  end

endmodule
