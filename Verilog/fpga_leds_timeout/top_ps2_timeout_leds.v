//============================================================================
// top_ps2_timeout_leds : demo en Tang Nano 9K para probar RX_PS2 con su
// watchdog de TIMEOUT (carpeta Recepcion_verilog).
//
// Depende SOLO de Recepcion_verilog: instancia RX_PS2 (= controlRX_PS2 +
// datapathRX_PS2). No usa PS2_FLUJO ni ningun otro modulo externo.
//
// Las lineas PS/2 son asincronas al reloj de 27 MHz y open-drain; este top
// las sincroniza y filtra antes de entregarlas a RX_PS2 (el mismo
// acondicionamiento del demo de LEDs original). leds_timeout_ctrl muestra el
// ultimo byte recibido y enciende todos los LEDs ante un error/timeout.
//============================================================================
module top_ps2_timeout_leds(
  input        clk27,
  input        rst_n,
  input        ps2_clk,
  input        ps2_dat,
  output [5:0] led_n
);

  wire rst = ~rst_n;   // reset sincrono activo en alto

  //--------------------------------------------------------------------------
  // Sincronizacion y filtrado de las lineas PS/2 al dominio de clk27.
  //--------------------------------------------------------------------------
  reg [1:0] clk_sync, dat_sync;
  reg [2:0] clk_filter;
  reg       ps2_clk_f;

  always @(posedge clk27) begin
    if (rst) begin
      clk_sync   <= 2'b11;
      dat_sync   <= 2'b11;
      clk_filter <= 3'b111;
      ps2_clk_f  <= 1'b1;
    end else begin
      clk_sync   <= {clk_sync[0], ps2_clk};
      dat_sync   <= {dat_sync[0], ps2_dat};
      clk_filter <= {clk_filter[1:0], clk_sync[1]};
      if (clk_filter == 3'b000)      ps2_clk_f <= 1'b0;
      else if (clk_filter == 3'b111) ps2_clk_f <= 1'b1;
    end
  end

  //--------------------------------------------------------------------------
  // Receptor PS/2 con watchdog (Recepcion_verilog).
  //--------------------------------------------------------------------------
  wire [7:0] data_rx;
  wire       error;
  wire       done;

  RX_PS2 u_rx(
    .clk(clk27),
    .rst(rst),
    .data_ps2(dat_sync[1]),
    .clk_ps2(ps2_clk_f),
    .data_rx(data_rx),
    .error(error),
    .done(done)
  );

  //--------------------------------------------------------------------------
  // Visualizacion en LEDs.
  //--------------------------------------------------------------------------
  wire [5:0] leds;

  leds_timeout_ctrl u_leds(
    .clk(clk27),
    .rst(rst),
    .data_rx(data_rx),
    .done(done),
    .error(error),
    .leds(leds)
  );

  // Los LEDs de la placa son activos en bajo.
  assign led_n = ~leds;

endmodule
