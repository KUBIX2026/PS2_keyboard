`timescale 1ns / 1ps

//============================================================================
// Testbench de top_ps2_timeout_leds: valida el demo que pasa el byte del
// teclado por el FLUJO PS/2 COMPLETO (PS2_FLUJO) hasta los LEDs.
//
// Mapeo de botones NES a LEDs (leds_ctrl):
//   0=A, 1=B, 2=Select, 3=Start, 4=Up, 5=Down, 6=Left, 7=Right.
//   A -> LED0+LED1 (dos de la izquierda), B -> LED4+LED5 (dos de la derecha).
//   LED2=Up, LED3=Down, LED4=Start|B, LED5=Select|B, LED0=Left|A, LED1=Right|A.
//
// Comprueba:
//   1. Cada boton enciende su(s) LED(s) al presionar (make) y los apaga al
//      soltar (break 0xF0).
//   2. A y B encienden los dos LEDs de cada extremo.
//   3. Paridad invalida: el flujo descarta el byte, los LEDs no cambian.
//   4. Timeout (teclado detenido a mitad de trama): el watchdog de RX_PS2
//      aborta; el flujo lo trata como error y los LEDs NO cambian.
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
    input [8*40-1:0] caso;
    begin
      if (led_n !== ~leds)
        $fatal(1, "%0s: esperado LED=%06b, recibido LED=%06b", caso, leds, ~led_n);
      else
        $display("[%0t] OK: %0s (LED=%06b)", $time, caso, ~led_n);
    end
  endtask

  // Presiona y suelta una tecla, verificando LEDs en make y break.
  task probar_boton;
    input [7:0] codigo;
    input [5:0] leds_make;
    input [8*40-1:0] nombre;
    begin
      enviar_byte(codigo, 1'b0);
      repeat (40) @(negedge clk27);
      verificar_leds(leds_make, nombre);
      enviar_byte(8'hF0, 1'b0);
      enviar_byte(codigo, 1'b0);
      repeat (40) @(negedge clk27);
      verificar_leds(6'b000000, nombre);   // tras soltar, LEDs apagados
    end
  endtask

  initial begin
    $dumpfile("top_ps2_timeout_leds_TB.vcd");
    $dumpvars(0, uut);

    repeat (4) @(negedge clk27);
    rst_n = 1'b1;
    repeat (20) @(negedge clk27);
    verificar_leds(6'b000000, "Reset");

    // 1) Cada boton del mando NES enciende su(s) LED(s).
    probar_boton(8'h3B, 6'b000011, "A (LED0+LED1, izquierda)");
    probar_boton(8'h42, 6'b110000, "B (LED4+LED5, derecha)");
    probar_boton(8'h29, 6'b100000, "Select (LED5)");
    probar_boton(8'h5A, 6'b010000, "Start (LED4)");
    probar_boton(8'h1D, 6'b000100, "Up (LED2)");
    probar_boton(8'h1B, 6'b001000, "Down (LED3)");
    probar_boton(8'h1C, 6'b000001, "Left (LED0)");
    probar_boton(8'h23, 6'b000010, "Right (LED1)");

    // 2) Dos botones a la vez: Up + Down -> LED2 y LED3.
    enviar_byte(8'h1D, 1'b0);
    enviar_byte(8'h1B, 1'b0);
    repeat (40) @(negedge clk27);
    verificar_leds(6'b001100, "Up+Down simultaneos");
    enviar_byte(8'hF0, 1'b0); enviar_byte(8'h1D, 1'b0);
    enviar_byte(8'hF0, 1'b0); enviar_byte(8'h1B, 1'b0);
    repeat (40) @(negedge clk27);
    verificar_leds(6'b000000, "Up+Down soltados");

    // 3) Paridad invalida: el flujo descarta el byte, LEDs no cambian.
    enviar_byte(8'h3B, 1'b0);             // A presionado (000011)
    repeat (40) @(negedge clk27);
    enviar_byte(8'h42, 1'b1);             // B con paridad mala -> descartado
    repeat (40) @(negedge clk27);
    verificar_leds(6'b000011, "Paridad invalida: A sigue, B no se activa");

    // Tras el error la FSM pasa por WAIT_IDLE: deja las lineas en reposo
    // >100us (2700 ciclos) para que 'idle' permita reintentar.
    ps2_dat = 1'b1; ps2_clk = 1'b1;
    repeat (3000) @(negedge clk27);

    // 4) Timeout: teclado detenido a mitad de trama. El watchdog de RX_PS2
    //    aborta; el flujo lo trata como error y los LEDs NO cambian.
    enviar_parcial(8'h42, 5);             // media trama de B y se detiene
    wait (uut.u_ps2_flujo.u_datapath.u_rx.error &&
          uut.u_ps2_flujo.u_datapath.rx_done);
    // Reposo para que WAIT_IDLE libere y el flujo quede listo.
    ps2_dat = 1'b1; ps2_clk = 1'b1;
    repeat (3000) @(negedge clk27);
    verificar_leds(6'b000011, "Timeout: A sigue, B no se activa");

    $display("PASS: flujo PS/2 completo -> LEDs NES (make/break, errores, timeout)");
    $finish;
  end

  initial begin
    #6000000;
    $fatal(1, "Tiempo de simulación agotado");
  end

endmodule
