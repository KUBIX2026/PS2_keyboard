// TOP para Tang Nano 9K: el mismo flujo PS/2 alimenta el byte NES
// que leds_ctrl muestra en los seis LEDs de la placa.
module top_ps2_leds(
  input        clk27,
  input        rst_n,
  input        ps2_clk,
  input        ps2_dat,
  output [5:0] led_n
);

  wire [7:0] out_RX;
  wire [5:0] leds;

  PS2_FLUJO u_ps2_flujo(
    .clk(clk27),
    .rst(~rst_n),
    .data_ps2(ps2_dat),
    .clk_ps2(ps2_clk),
    .out_RX(out_RX)
  );

  leds_ctrl u_leds(
    .out_RX(out_RX),
    .leds(leds)
  );

  // Los LEDs de la placa son activos en bajo.
  assign led_n = ~leds;

endmodule
