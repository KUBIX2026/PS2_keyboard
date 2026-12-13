//============================================================================
// top_ps2_flujo : wrapper de FPGA para PS2_FLUJO en la Tang Nano 9K.
//
// Expone los 8 bits de out_RX (uno por boton NES). La placa solo tiene 6 LEDs
// integrados (activos en bajo), asi que los bits 0..5 van a esos LEDs y los
// bits 6 (Left) y 7 (Right) salen a dos pines del header (activos en alto).
//
//   clk27   : reloj de 27 MHz de la placa (pin 52).
//   rst_n   : boton de reset S1, activo en bajo (pin 4).
//   ps2_clk : linea CLK del teclado PS/2.
//   ps2_dat : linea DATA del teclado PS/2.
//   led_n   : 6 LEDs integrados, activos en bajo -> out_RX[5:0].
//   btn_hi  : 2 pines del header, activos en alto -> out_RX[7:6].
//
// Mapeo bit -> boton: 0=A 1=B 2=Select 3=Start 4=Up 5=Down 6=Left 7=Right.
//============================================================================
module top_ps2_flujo(
  input        clk27,
  input        rst_n,
  input        ps2_clk,
  input        ps2_dat,
  output [5:0] led_n,
  output [1:0] btn_hi
);

  wire [7:0] out_RX;

  PS2_FLUJO u_ps2_flujo(
    .clk(clk27),
    .rst(~rst_n),
    .data_ps2(ps2_dat),
    .clk_ps2(ps2_clk),
    .out_RX(out_RX)
  );

  // LEDs integrados activos en bajo: out_RX[0]..out_RX[5].
  assign led_n = ~out_RX[5:0];

  // Pines del header activos en alto: out_RX[6] (Left), out_RX[7] (Right).
  assign btn_hi = out_RX[7:6];

endmodule
