//============================================================================
// leds_ctrl : mapea el byte de botones NES (out_RX de PS2_FLUJO) a los 6 LEDs.
//
// Indices de out_RX:
//   0=A, 1=B, 2=Select, 3=Start, 4=Up, 5=Down, 6=Left, 7=Right.
//
// A comparte los DOS LEDs de la izquierda (LED0, LED1) con Left y Right.
// B comparte los DOS LEDs de la derecha (LED4, LED5) con Start y Select.
// Cada LED esta encendido mientras el boton correspondiente este presionado
// (el flujo maneja make/break con F0 internamente).
//============================================================================
module leds_ctrl(
  input  [7:0] out_RX,
  output [5:0] leds
);

  assign leds[0] = out_RX[6] | out_RX[0]; // Left   o A
  assign leds[1] = out_RX[7] | out_RX[0]; // Right  o A
  assign leds[2] = out_RX[4];             // Up
  assign leds[3] = out_RX[5];             // Down
  assign leds[4] = out_RX[3] | out_RX[1]; // Start  o B
  assign leds[5] = out_RX[2] | out_RX[1]; // Select o B

endmodule
