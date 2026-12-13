// Bloques del datapath: RX_TECLADO, COMP_ERR, ID_TRAMA, VALID_i, banderas F0/E0,
// OUT_RX (registro de botones) y COMP_DONE:
// out_RX[i] <= ~F0 vive aqui, como parte de la logica principal.
module datapathPS2_FLUJO #( parameter AV = 2700 ) (
  input        clk,
  input        rst,          // reset duro (global o START)
  input        data_ps2,
  input        clk_ps2,
  input        load_rx,
  input        set_f0,
  input        set_e0,
  input        wr_out,
  input        irq,
  input        wait_idle,
  output       idle,
  input        clean,        // limpieza parcial: F0, E0, count_done_reg

  output       rx_done,
  output       comp_err,
  output       is_f0,
  output       is_e0,
  output       valid_i,
  output       duplicate_make,
  output       done_t,
  output [7:0] out_RX
);

  // Lleva las lineas asincronas al reloj del sistema (2 FF) y filtra CLK
  // (3 muestras consecutivas), igual que el demo de LEDs.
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

  // RX_TECLADO (con su FSM TIMEOUT paralela) y comparacion directa del error.
  wire [7:0] rx_byte;
  // COMP_ERR se consulta en RX cuando rx_done valida el error.
  reg  [7:0] data_rx;

  localparam IDLE_WIDTH = AV > 1 ? $clog2(AV) : 1;
  reg [IDLE_WIDTH-1:0] idle_count;
  wire lines_high = clk_ps2_f && data_sync[1];
  assign idle = wait_idle && lines_high && idle_count == AV-1;
  always @(posedge clk) begin
    if (rst || !wait_idle || !lines_high) idle_count <= 0;
    else if (!idle) idle_count <= idle_count + 1'b1;
  end

  RX_PS2 #(.AV(AV)) u_rx(
    .clk(clk), .rst(rst || wait_idle), .data_ps2(data_sync[1]), .clk_ps2(clk_ps2_f),
    .data_rx(rx_byte), .error(comp_err), .done(rx_done)
  );

  always @(posedge clk) begin
    if (rst) begin
      data_rx  <= 8'h00;
    end else if (load_rx) begin
      data_rx  <= rx_byte;
    end
  end

  // Banderas de prefijo. Persisten entre bytes hasta RESET. El break de una
  // tecla extendida es  E0 F0 codigo : E0 sobrevive al F0 (F0 no pasa por RESET).
  reg F0, E0;

  always @(posedge clk) begin
    if (rst || clean) begin
      F0 <= 1'b0;
      E0 <= 1'b0;
    end else begin
      if (set_f0) F0 <= 1'b1;
      if (set_e0) E0 <= 1'b1;
    end
  end

  // ID_TRAMA y VALID_i: combinacionales sobre data_rx (estable desde que se
  // carga hasta el siguiente byte), asi que no hace falta registrar i.
  wire [2:0] indice;

  ID_trama u_id(
    .data_rx(data_rx), .E0(E0),
    .is_f0(is_f0), .is_e0(is_e0), .indice(indice), .valid_i(valid_i)
  );

  // OUT_RX: out_RX[i] <= ~F0  (1 = presionado, 0 = soltado).
  reg [7:0] out_reg;

  always @(posedge clk) begin
    if (rst)         out_reg <= 8'h00;
    else if (wr_out) out_reg[indice] <= ~F0;
  end

  assign out_RX = out_reg;
  assign duplicate_make = !F0 && out_reg[indice];

  // El flanco de escritura cuenta como inicio del primer ciclo de IRQ.
  reg [4:0] count_done_reg;

  always @(posedge clk) begin
    if (rst || clean) count_done_reg <= 5'd0;
    else if (wr_out) count_done_reg <= 5'd29;
    else if (irq && !done_t) count_done_reg <= count_done_reg - 5'd1;
  end

  assign done_t = (count_done_reg == 5'd0);

endmodule
