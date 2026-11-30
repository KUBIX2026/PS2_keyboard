// Visualiza los botones activos del byte NES. A comparte LED1 y LED2
// con Left y Right. B comparte LED5 y LED6 con Start y Select.
module leds_ctrl(
  input  [7:0] out_RX,
  output [5:0] leds
);

  assign leds[0] = out_RX[6] | out_RX[0]; // Left o A
  assign leds[1] = out_RX[7] | out_RX[0]; // Right o A
  assign leds[2] = out_RX[4];             // Up
  assign leds[3] = out_RX[5];             // Down
  assign leds[4] = out_RX[3] | out_RX[1]; // Start o B
  assign leds[5] = out_RX[2] | out_RX[1]; // Select o B

endmodule
