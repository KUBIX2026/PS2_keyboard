`timescale 1ns / 1ps

//============================================================================
// PS2_FLUJO_TIMEOUT_TB : verifica que el watchdog de timeout de RX_PS2
// funciona a nivel del FLUJO GENERAL.
//
// Cuando el teclado deja de transmitir a mitad de trama, RX_PS2 aborta
// (rx_done=1, error=1, data_rx=0). El flujo lo ve en COMP_ERR como una trama
// con error y la descarta (COMP_ERR=1 -> RX), sin alterar out_RX ni colgarse.
//
// Casos:
//   1. Tecla valida -> out_RX cambia (operacion normal).
//   2. Media trama + teclado detenido -> el watchdog aborta; out_RX NO cambia
//      y el flujo sigue vivo (no se queda bloqueado).
//   3. Tras el aborto, otra tecla valida se procesa normal (recuperacion).
//
// El watchdog usa T_COUNT = 14*AV = 31500 ciclos (~315 us con clk de 10 ns).
//============================================================================
module PS2_FLUJO_TIMEOUT_TB;

  reg clk = 1'b0;
  reg rst = 1'b1;
  reg data_ps2 = 1'b1;
  reg clk_ps2 = 1'b1;
  wire [7:0] out_RX;

  PS2_FLUJO uut(
    .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .out_RX(out_RX)
  );

  always #5 clk = ~clk;   // periodo 10 ns

  // Envia un bit PS/2 completo.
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

  // Trama completa de 11 bits: start(0) + data[8] + paridad impar + stop(1).
  task enviar_byte;
    input [7:0] dato;
    reg [10:0] trama;
    integer k;
    begin
      trama = {1'b1, (~^dato), dato, 1'b0};
      for (k = 0; k < 11; k = k + 1)
        enviar_bit(trama[k]);
      data_ps2 = 1'b1;
    end
  endtask

  // Envia solo 'n' bits de una trama y deja el teclado en reposo (para el timeout).
  task enviar_parcial;
    input [7:0] dato;
    input integer n;
    reg [10:0] trama;
    integer k;
    begin
      trama = {1'b1, (~^dato), dato, 1'b0};
      for (k = 0; k < n; k = k + 1)
        enviar_bit(trama[k]);
      data_ps2 = 1'b1;
      clk_ps2  = 1'b1;   // el teclado deja de transmitir
    end
  endtask

  task verificar;
    input [7:0] esperado;
    input [8*48-1:0] caso;
    begin
      if (out_RX !== esperado)
        $fatal(1, "%0s: esperado %02h, recibido %02h", caso, esperado, out_RX);
      else
        $display("[%0t] OK: %0s (out_RX=%02h)", $time, caso, out_RX);
    end
  endtask

  // Observa el pulso de aborto del receptor (done con error) para sincronizar.
  wire rx_done  = uut.u_datapath.rx_done;
  wire rx_error = uut.u_datapath.u_rx.error;
  reg  visto_abort;

  always @(posedge clk)
    if (!rst && rx_done && rx_error) visto_abort <= 1'b1;

  initial begin
    $dumpfile("PS2_FLUJO_TIMEOUT_TB.vcd");
    $dumpvars(0, uut);

    visto_abort = 1'b0;
    repeat (4) @(negedge clk);
    rst = 1'b0;
    repeat (20) @(negedge clk);
    verificar(8'h00, "Reset");

    // 1) Tecla valida: 0x5A (Start) -> out_RX bit 3 = 1 (0x08).
    enviar_byte(8'h5A);
    repeat (40) @(negedge clk);
    verificar(8'h08, "Tecla valida presiona Start");

    // 2) Media trama + teclado detenido -> el watchdog debe abortar.
    enviar_parcial(8'h42, 5);   // envia start + 4 bits de 0x42 (B) y se detiene
    // Espera a que el receptor dispare el aborto (done + error).
    wait (visto_abort);
    $display("[%0t] watchdog de RX_PS2 disparó el aborto", $time);
    // Tras el error la FSM pasa por WAIT_IDLE: con las lineas ya en reposo,
    // deja pasar >100us (2700 ciclos) para que 'idle' permita reintentar.
    data_ps2 = 1'b1; clk_ps2 = 1'b1;
    repeat (3000) @(negedge clk);
    verificar(8'h08, "Timeout no altera out_RX (B no se activó)");

    // 3) Recuperacion: el flujo sigue vivo y procesa otra tecla valida.
    enviar_byte(8'h29);   // Select -> bit 2 (0x04); acumulado 0x08|0x04 = 0x0C
    repeat (40) @(negedge clk);
    verificar(8'h0C, "Recuperación: Select tras el timeout");

    if (!visto_abort)
      $fatal(1, "El watchdog nunca abortó en el flujo");

    $display("PASS: timeout del watchdog funciona en el flujo general");
    $finish;
  end

  initial begin
    #800000 $fatal(1, "Tiempo de simulación agotado (no expiró el watchdog)");
  end

endmodule
