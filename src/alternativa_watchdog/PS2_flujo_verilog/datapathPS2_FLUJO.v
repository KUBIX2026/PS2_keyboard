// Bloques del datapath: RX_TECLADO, COMP_ERR, ID_TRAMA, VALID_i,
// SALIDA_NES y COMP_DONE.
//
// SALIDA_NES esta implementado INLINE en este datapath (no es un modulo de
// otra carpeta): es el bloque "SALIDA_NES" del diagrama flujo_ps2.png, con
// los registros out_RX, F0 y E0. Mantiene el estado de botones y de los
// prefijos de break (F0) y extendido (E0) entre bytes.
module datapathPS2_FLUJO(
  input        clk,
  input        rst,       // reinicio de RECEPCION (rst_dp: START/WAIT_IDLE).
                          // NO borra el registro de botones NES.
  input        rst_sys,   // reset GLOBAL del sistema (boton/POR): borra todo,
                          // incluido out_RX, F0/E0 y el contador idle.
  input        data_ps2,
  input        clk_ps2,
  input        load_rx,
  input        load_i,
  input        salida_start,
  input        count_done,
  input        clear_done,

  output       rx_done,
  output reg   comp_err,
  output       is_f0,
  output       is_e0,
  output       idx_valid,
  output       valid_i,
  output       rx_complete,   // "done" del sistema: recepcion completa (COMP_DONE)
  output       idle,          // WAIT_IDLE: 1 cuando la linea lleva ~100us en reposo
  output [7:0] out_RX
);

  localparam [3:0] I_INVALIDO = 4'hF;  // -1 en complemento a dos.

  // Lleva las lineas asincronas al reloj del sistema. El filtro de CLK
  // replica el acondicionamiento del demo de LEDs.
  reg [1:0] clk_sync, data_sync;
  reg [2:0] clk_filter;
  reg       clk_ps2_f;

  always @(posedge clk) begin
    if (rst) begin
      clk_sync   <= 2'b11;
      data_sync  <= 2'b11;
      clk_filter <= 3'b111;
      clk_ps2_f  <= 1'b1;
    end else begin
      clk_sync   <= {clk_sync[0], clk_ps2};
      data_sync  <= {data_sync[0], data_ps2};
      clk_filter <= {clk_filter[1:0], clk_sync[1]};
      if (clk_filter == 3'b000)      clk_ps2_f <= 1'b0;
      else if (clk_filter == 3'b111) clk_ps2_f <= 1'b1;
    end
  end

  // RX_TECLADO y COMP_ERR: el byte y el error se guardan juntos con rx_done.
  wire [7:0] rx_byte;
  wire       rx_error;
  reg  [7:0] data_rx;

  RX_PS2 u_rx(
    .clk(clk), .rst(rst), .data_ps2(data_sync[1]), .clk_ps2(clk_ps2_f),
    .data_rx(rx_byte), .error(rx_error), .done(rx_done)
  );

  always @(posedge clk) begin
    if (rst) begin
      data_rx  <= 8'h00;
      comp_err <= 1'b0;
    end else if (load_rx) begin
      data_rx  <= rx_byte;
      comp_err <= rx_error;
    end
  end

  // ID_TRAMA (combinacional). Recibe la bandera E0 acumulada para descartar
  // teclas extendidas (!E0). Carga i solo para un scancode reconocido; los
  // prefijos F0/E0 y los codigos desconocidos conservan el valor de i.
  wire [2:0] indice;
  reg  [3:0] i;

  // Estado de prefijos del bloque SALIDA_NES (necesario para ID_TRAMA).
  reg F0, E0;

  ID_trama u_id(
    .data_rx(data_rx), .E0(E0),
    .is_f0(is_f0), .is_e0(is_e0), .indice(indice), .idx_valid(idx_valid)
  );

  always @(posedge clk) begin
    if (rst || clear_done) begin
      i <= I_INVALIDO;
    end else if (load_i && idx_valid) begin
      i <= {1'b0, indice};
    end
  end

  assign valid_i = (i != I_INVALIDO);

  //--------------------------------------------------------------------------
  // SALIDA_NES (inline): registros out_RX, F0 y E0.
  //   salida_start : pulso que ordena procesar el byte actual.
  //   clear_done   : pulso al finalizar DONE -> limpia F0 y E0.
  // En la etapa ID_TRAMA solo se procesa un prefijo (F0/E0) o un codigo
  // desconocido; la actualizacion de un boton ocurre en SALIDA_NES.
  // Semantica NES: out_RX[i] = ~F0 (presionado=1 en make, soltado=0 en break).
  //--------------------------------------------------------------------------
  reg [7:0] out_reg;

  initial begin
    out_reg = 8'h00;
    F0      = 1'b0;
    E0      = 1'b0;
  end

  always @(posedge clk) begin
    if (rst_sys) begin
      // Solo el reset GLOBAL borra el estado de botones; un reinicio de
      // recepcion (rst_dp) NO debe perder las teclas ya presionadas.
      out_reg <= 8'h00;
      F0      <= 1'b0;
      E0      <= 1'b0;
    end else if (clear_done) begin
      // Fin de trama: limpia ambos prefijos (consumidos).
      F0 <= 1'b0;
      E0 <= 1'b0;
    end else if (salida_start) begin
      if (is_f0) begin
        F0 <= 1'b1;                 // break: espera el scancode soltado
      end else if (is_e0) begin
        E0 <= 1'b1;                 // extendido: marca el prefijo
      end else if (valid_i && !load_i) begin
        out_reg[i[2:0]] <= ~F0;     // boton: presionado (make) / soltado (break)
      end else begin
        F0 <= 1'b0;                 // codigo desconocido: limpia F0
        E0 <= 1'b0;
      end
    end
  end

  assign out_RX = out_reg;

  //--------------------------------------------------------------------------
  // COUNT_DONE + COMP_DONE (segun flujo_ps2.png):
  //   COUNT_DONE : contador DESCENDENTE. Arranca en DONE_INIT y decrementa
  //                un paso por cada pulso 'count_done' del control.
  //   COMP_DONE  : compara count_done_r == 0. Su salida 'rx_complete' es el
  //                "done" del sistema: indica que se completo una recepcion.
  //
  // DONE_INIT fija cuantos ciclos dura la ventana DONE antes de dar por
  // terminada la recepcion. Cambielo aqui para ajustar esa duracion.
  //--------------------------------------------------------------------------
  localparam [4:0] DONE_INIT = 5'd30;   // <-- valor de arranque del contador

  reg [4:0] count_done_r;               // registro del contador (CONTADOR)

  always @(posedge clk) begin
    if (rst_sys || rst || clear_done) begin
      count_done_r <= DONE_INIT;        // recarga al valor inicial
    end else if (count_done) begin
      count_done_r <= count_done_r - 5'd1;   // decrementa
    end
  end

  // 'rx_complete' = salida del COMP_DONE: recepcion completa (count_done == 0).
  assign rx_complete = (count_done_r == 5'd0);

  //--------------------------------------------------------------------------
  // WAIT_IDLE (bloque del diagrama flujo_idle.png): detecta el hueco de
  // reposo entre tramas. PS/2 deja DATA y CLK en alto (reposo) entre teclas.
  // idle_cnt cuenta ciclos de CLK_SYS mientras AMBAS lineas (ya sincronizadas
  // y filtradas) esten en alto; si alguna baja, se reinicia. Cuando alcanza
  // IDLE_CYCLES, 'idle' = 1: es seguro reiniciar el protocolo sin corrimiento.
  //   IDLE_CYCLES ~ 100 us a 27 MHz = 2700 ciclos.
  //--------------------------------------------------------------------------
  localparam integer IDLE_CYCLES = 2700;    // ~100 us a 27 MHz
  localparam integer IW          = 12;      // ancho: 2700 cabe en 12 bits

  wire linea_reposo = data_sync[1] & clk_ps2_f;   // ambas lineas en alto

  reg [IW-1:0] idle_cnt;
  initial idle_cnt = {IW{1'b0}};

  always @(posedge clk) begin
    if (rst_sys || !linea_reposo)
      idle_cnt <= {IW{1'b0}};               // actividad o reset global -> reinicia
    else if (idle_cnt != IDLE_CYCLES[IW-1:0])
      idle_cnt <= idle_cnt + 1'b1;          // cuenta mientras hay reposo
  end

  assign idle = (idle_cnt == IDLE_CYCLES[IW-1:0]);

endmodule
