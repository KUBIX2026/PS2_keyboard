//============================================================================
// top_ps2_cpu_leds : TOP para Tang Nano 9K de la integracion CPU + PS/2 + LEDs.
//
// Analogo al demo fpga_leds_verilog/top_ps2_leds.v, pero ahora los LEDs los
// controla la CPU femtoRV32 por software: el firmware lee el teclado PS/2 por
// MMIO, calcula el patron de LEDs y lo escribe en el periferico de LEDs.
//
//   clk27   : reloj de 27 MHz de la placa.
//   rst_n   : boton de reset S1 (activo en bajo).
//   ps2_clk : linea CLK del conector PS/2.
//   ps2_dat : linea DATA del conector PS/2.
//   led_n   : 6 LEDs integrados (activos en BAJO).
//============================================================================
module top_ps2_cpu_leds(
  input        clk27,
  input        rst_n,
  input        ps2_clk,
  input        ps2_dat,
  output [5:0] led_n
);

  wire [5:0] leds;   // patron activo en alto que genera la CPU

  SOC_ps2_leds u_soc(
    .clk(clk27),
    .resetn(rst_n),      // reset activo en bajo (S1), igual que en el SOC ejemplo
    .clk_ps2(ps2_clk),
    .data_ps2(ps2_dat),
    .leds(leds)
  );

  // Los LEDs de la placa son activos en bajo.
  assign led_n = ~leds;

endmodule
