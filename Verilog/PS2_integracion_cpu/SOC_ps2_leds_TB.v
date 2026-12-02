`timescale 1ns / 1ps
//============================================================================
// SOC_ps2_leds_TB : prueba de integracion CPU + PS/2 + LEDs.
//
// Ejercita la cadena completa: teclado PS/2 -> peripheral_ps2 -> CPU (firmware
// ps2_leds.c lee botones y calcula el patron) -> peripheral_leds -> salida
// 'leds'. El TB presiona teclas en la linea PS/2 y comprueba el patron de LEDs
// que produce la CPU, con el mismo mapeo que el demo leds_ctrl.v.
//
// Usa el firmware firmware_leds.hex (generado por el Makefile desde ps2_leds.c).
// bram.v hace $readmemh("./firmware.hex"), asi que el Makefile copia
// firmware_leds.hex a firmware.hex antes de simular.
//
// Mapeo esperado tecla -> LED (activo en alto, LED0..LED5):
//   LED0 = Left  o A     LED3 = Down
//   LED1 = Right o A     LED4 = Start  o B
//   LED2 = Up            LED5 = Select o B
//============================================================================
module SOC_ps2_leds_TB;

  reg clk = 1'b0;
  reg resetn = 1'b0;
  reg clk_ps2  = 1'b1;
  reg data_ps2 = 1'b1;
  wire [5:0] leds;

  SOC_ps2_leds uut(
    .clk(clk),
    .resetn(resetn),
    .clk_ps2(clk_ps2),
    .data_ps2(data_ps2),
    .leds(leds)
  );

  always #5 clk = ~clk;   // 100 MHz en simulacion

  // ----------- Envio de tramas PS/2 (igual que el demo) -------------------
  task enviar_bit;
    input bit_ps2;
    begin
      data_ps2 = bit_ps2;
      repeat (12) @(negedge clk);
      clk_ps2 = 1'b0;
      repeat (12) @(negedge clk);
      clk_ps2 = 1'b1;
      repeat (12) @(negedge clk);
    end
  endtask

  task enviar_byte;
    input [7:0] dato;
    reg [10:0] trama;
    integer k;
    begin
      trama = {1'b1, (~^dato), dato, 1'b0};   // parada, paridad impar, dato, inicio
      for (k = 0; k < 11; k = k + 1)
        enviar_bit(trama[k]);
      data_ps2 = 1'b1;
    end
  endtask

  task comprobar_leds;
    input [5:0] esperado;
    input [8*48-1:0] caso;
    begin
      // Dar tiempo a la CPU a ejecutar varias vueltas del bucle.
      repeat (600) @(negedge clk);
      if (leds !== esperado)
        $fatal(1, "%0s: leds=%b, esperado %b", caso, leds, esperado);
      else
        $display("OK %0s: leds=%b", caso, leds);
    end
  endtask

  initial begin
    $dumpfile("SOC_ps2_leds_TB.vcd");
    $dumpvars(0, SOC_ps2_leds_TB);

    resetn = 1'b0;
    repeat (8) @(negedge clk);
    resetn = 1'b1;

    comprobar_leds(6'b000000, "Reset: LEDs apagados");

    // Up (0x1D) -> LED2
    enviar_byte(8'h1D);
    comprobar_leds(6'b000100, "Up -> LED2");

    // A (0x3B) -> LED0 + LED1 (ademas de Up)
    enviar_byte(8'h3B);
    comprobar_leds(6'b000111, "A -> LED0+LED1 (con Up)");

    // Soltar A: 0xF0 + 0x3B -> quedan solo LED2 (Up)
    enviar_byte(8'hF0);
    enviar_byte(8'h3B);
    comprobar_leds(6'b000100, "Soltar A -> queda LED2 (Up)");

    // B (0x42) -> LED4 + LED5 (ademas de Up)
    enviar_byte(8'h42);
    comprobar_leds(6'b110100, "B -> LED4+LED5 (con Up)");

    $display("PASS: integracion CPU + PS/2 + LEDs");
    $finish;
  end

  initial begin
    #3000000;
    $fatal(1, "Tiempo de simulacion agotado");
  end

endmodule
