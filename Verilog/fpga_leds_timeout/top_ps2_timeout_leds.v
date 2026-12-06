//============================================================================
// top_ps2_timeout_leds : demo en Tang Nano 9K del FLUJO PS/2 COMPLETO.
//
// El byte del teclado pasa por todo el flujo (PS2_FLUJO):
//   RX_PS2 (recepcion + watchdog) -> ID_trama (identificacion) ->
//   SALIDA_NES (registro de botones estilo mando NES, make/break con F0/E0).
//
// PS2_FLUJO entrega out_RX[7:0], un bit por boton del mando NES. leds_ctrl
// enciende cada LED segun el boton presionado; A y B comparten los dos LEDs
// de cada extremo. Un LED queda encendido solo mientras su boton esta
// presionado (el flujo maneja el break 0xF0 internamente).
//
// PS2_FLUJO sincroniza y filtra internamente las lineas PS/2, por lo que
// aqui se conectan directamente ps2_clk / ps2_dat.
//============================================================================
module top_ps2_timeout_leds(
  input        clk27,
  input        rst_n,
  input        ps2_clk,
  input        ps2_dat,
  output [5:0] led_n
);

  wire [7:0] out_RX;
  wire [5:0] leds;

  // Flujo PS/2 completo (recepcion -> identificacion -> salida NES).
  PS2_FLUJO u_ps2_flujo(
    .clk(clk27),
    .rst(~rst_n),
    .data_ps2(ps2_dat),
    .clk_ps2(ps2_clk),
    .out_RX(out_RX)
  );

  // Mapeo de botones NES a los 6 LEDs de la placa.
  leds_ctrl u_leds(
    .out_RX(out_RX),
    .leds(leds)
  );

  // Los LEDs de la placa son activos en bajo.
  assign led_n = ~leds;

endmodule
