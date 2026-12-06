`timescale 1ns / 1ps

//============================================================================
// Testbench de top_ps2_timeout_leds: valida el demo que prueba RX_PS2 con su
// watchdog. Comprueba:
//   1. Recepcion correcta -> LEDs muestran los 6 bits bajos del byte.
//   2. Paridad invalida    -> LEDs = 111111 (error).
//   3. Timeout a mitad de trama -> LEDs = 111111 (aborto del watchdog),
//      y recuperacion con una trama valida posterior.
//============================================================================
module top_ps2_timeout_leds_TB;

  reg clk27 = 1'b0;
  reg rst_n = 1'b0;
  reg ps2_clk = 1'b1;
  reg ps2_dat = 1'b1;
  wire [5:0] led_n;

  top_ps2_timeout_leds uut(
    .clk27(clk27), .rst_n(rst_n), .ps2_clk(ps2_clk), .ps2_dat(ps2_dat),
    .led_n(led_n)
  );

  always #18 clk27 = ~clk27;   // ~27.8 MHz

  // Envia un bit PS/2 (flanco de bajada de ps2_clk captura el bit).
  task enviar_bit;
    input dato;
    begin
      ps2_dat = dato;
      repeat (12) @(negedge clk27);
      ps2_clk = 1'b0;
      repeat (12) @(negedge clk27);
      ps2_clk = 1'b1;
      repeat (12) @(negedge clk27);
    end
  endtask

  // Trama completa de 11 bits: start(0) + data[8] + paridad + stop(1).
  task enviar_byte;
    input [7:0] dato;
    input error_paridad;
    reg [10:0] trama;
    integer k;
    begin
      trama = {1'b1, ((~^dato) ^ error_paridad), dato, 1'b0};
      for (k = 0; k < 11; k = k + 1)
        enviar_bit(trama[k]);
      ps2_dat = 1'b1;
    end
  endtask

  // Envia solo 'n' bits de una trama y deja el teclado quieto (para el timeout).
  task enviar_parcial;
    input [7:0] dato;
    input integer n;
    reg [10:0] trama;
    integer k;
    begin
      trama = {1'b1, (~^dato), dato, 1'b0};
      for (k = 0; k < n; k = k + 1)
        enviar_bit(trama[k]);
      ps2_dat = 1'b1;
      ps2_clk = 1'b1;   // reposo: sin mas flancos
    end
  endtask

  task verificar_leds;
    input [5:0] leds;
    input [8*32-1:0] caso;
    begin
      if (led_n !== ~leds)
        $fatal(1, "%0s: esperado LED=%06b, recibido LED=%06b", caso, leds, ~led_n);
    end
  endtask

  initial begin
    $dumpfile("top_ps2_timeout_leds_TB.vcd");
    $dumpvars(0, uut);

    repeat (4) @(negedge clk27);
    rst_n = 1'b1;
    repeat (20) @(negedge clk27);
    verificar_leds(6'b000000, "Reset");

    // 1) Recepcion correcta: 0x5A -> LEDs = 5A[5:0] = 011010
    enviar_byte(8'h5A, 1'b0);
    repeat (40) @(negedge clk27);
    verificar_leds(6'b011010, "Byte 0x5A correcto");

    // 2) Paridad invalida: LEDs = 111111 (error)
    enviar_byte(8'h3C, 1'b1);
    repeat (40) @(negedge clk27);
    verificar_leds(6'b111111, "Paridad invalida");

    // 3) Timeout: envia medio frame y detiene el teclado (falla de envio).
    enviar_parcial(8'h5A, 5);
    // Espera al pulso de aborto del watchdog (T_COUNT = 14*AV = 31500 ciclos).
    // Sincronizarse con 'done' es mas robusto que contar ciclos fijos.
    @(posedge uut.u_rx.done);
    repeat (2) @(negedge clk27);
    verificar_leds(6'b111111, "Timeout: watchdog abortó");

    // Recuperacion: una trama valida vuelve a mostrar el byte.
    enviar_byte(8'h29, 1'b0);   // 0x29 -> 29[5:0] = 101001
    repeat (40) @(negedge clk27);
    verificar_leds(6'b101001, "Recepción válida tras timeout");

    $display("PASS: demo de timeout (RX_PS2 + watchdog) sobre LEDs");
    $finish;
  end

  initial begin
    #3000000;
    $fatal(1, "Tiempo de simulación agotado");
  end

endmodule
