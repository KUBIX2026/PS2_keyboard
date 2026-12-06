`timescale 1ns / 1ps
`define SIMULATION

//============================================================================
// Testbench del watchdog de TIMEOUT (alternativa B), medido por TRAMA.
//
// El presupuesto T_COUNT = 12*AV cubre la trama COMPLETA: desde que llega el
// bit de start, el contador corre de corrido y NO se reinicia en cada bit.
// Si la trama no se completa dentro de ese presupuesto, se aborta
// (error=1, data_rx=0, pulso de done).
//
// Casos:
//   1. Trama completa dentro del presupuesto -> NO aborta (recepcion normal).
//   2. Trama que empieza pero no se completa a tiempo -> aborta.
//      (Se envian unos bits y el teclado se detiene; el contador de TRAMA
//       llega a 0 sin alcanzar el estado DONE.)
//   3. Recuperacion: una trama valida posterior se recibe normal.
//
// AV = 2250, T_COUNT = 27000 (periodo clk = 20 ns): la trama dispone de
// 27000 ciclos ~ 540 us para completarse.
//============================================================================
module RX_PS2_TIMEOUT_TB;

 reg clk;
 reg rst;
 reg data_ps2;
 reg clk_ps2;
 wire [7:0] data_rx;
 wire       error;
 wire       done;

 RX_PS2 uut( .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
             .data_rx(data_rx), .error(error), .done(done) );

 parameter PERIOD = 20;
 initial begin clk = 0; forever #(PERIOD/2) clk = ~clk; end

 initial begin rst = 0; data_ps2 = 1; clk_ps2 = 1; end

 // Envia un bit PS/2 completo (NEG_CLK -> DEC_SH -> POS_CLK -> COMP_BITC).
 task send_bit;
   input b;
   begin
     data_ps2 = b; clk_ps2 = 1'b1;
     repeat (4) @(posedge clk);
     clk_ps2 = 1'b0;
     repeat (4) @(posedge clk);
     clk_ps2 = 1'b1;
     repeat (4) @(posedge clk);
   end
 endtask

 integer i;
 reg [10:0] frame;
 reg saw_timeout;

 // Captura cualquier pulso de done y reporta.
 always @(posedge done)
   $display("[%0t] done: data_rx=0x%02h error=%b", $time, data_rx, error);

 initial begin
   saw_timeout = 0;
   #20 rst = 1; @(posedge clk); @(negedge clk); rst = 0;

   // --- Caso 1: trama completa dentro del presupuesto -> sin error ---
   frame = {1'b1, 1'b1, 8'h5A, 1'b0};  // 0x5A, paridad impar correcta
   for (i = 0; i < 11; i = i + 1)
     send_bit(frame[i]);
   @(posedge clk);
   if (data_rx !== 8'h5A || error !== 1'b0)
     $fatal(1, "Caso 1: se esperaba 0x5A sin error, hubo 0x%02h err=%b",
            data_rx, error);
   $display("[%0t] OK: trama completa a tiempo (data_rx=0x5A)", $time);

   repeat (20) @(posedge clk);

   // --- Caso 2: la trama empieza pero no se completa a tiempo -> aborta ---
   // Se envian start + 4 bits y el teclado se detiene. El contador de TRAMA,
   // ya en marcha desde el start, llega a 0 antes de completar los 11 bits.
   frame = {1'b1, 1'b1, 8'h5A, 1'b0};
   for (i = 0; i < 5; i = i + 1)
     send_bit(frame[i]);
   clk_ps2 = 1'b1;   // reposo: el teclado deja de transmitir

   @(posedge done);
   if (error !== 1'b1)
     $fatal(1, "Caso 2: se esperaba error=1, hubo error=%b", error);
   // Al anunciarse el done del aborto, data_rx ya debe estar en 0.
   if (data_rx !== 8'h00)
     $fatal(1, "Caso 2: se esperaba data_rx=0, hubo 0x%02h", data_rx);
   saw_timeout = 1;
   $display("[%0t] OK: trama incompleta abortada por timeout de TRAMA", $time);

   // --- Caso 3: recuperacion con una trama valida ---
   repeat (20) @(posedge clk);
   frame = {1'b1, 1'b1, 8'h5A, 1'b0};
   for (i = 0; i < 11; i = i + 1)
     send_bit(frame[i]);
   @(posedge clk);
   if (data_rx !== 8'h5A || error !== 1'b0)
     $fatal(1, "Caso 3: se esperaba 0x5A sin error, hubo 0x%02h err=%b",
            data_rx, error);
   $display("[%0t] OK: recepción válida tras el aborto (data_rx=0x5A)", $time);

   if (!saw_timeout) $fatal(1, "Nunca se observó el timeout");
   $display("PASS: watchdog de timeout por trama");
   $finish;
 end

 initial begin
   $dumpfile("RX_PS2_TIMEOUT_TB.vcd");
   $dumpvars(-1, uut);
   #2000000 $fatal(1, "Tiempo de simulación agotado (no expiró el watchdog)");
 end

endmodule
