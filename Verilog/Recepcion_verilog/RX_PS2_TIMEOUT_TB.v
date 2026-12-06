`timescale 1ns / 1ps
`define SIMULATION

//============================================================================
// Testbench del watchdog de TIMEOUT (alternativa B), medido por TRAMA, con
// temporizacion REALISTA del teclado PS/2.
//
// El presupuesto T_COUNT = 14*AV cubre la trama COMPLETA: desde que llega el
// bit de start, el contador corre de corrido y NO se reinicia en cada bit.
// Si la trama no se completa dentro de ese presupuesto, se aborta
// (error=1, data_rx=0, pulso de done).
//
// Para que la prueba sea representativa, cada bit PS/2 dura ~AV ciclos de clk
// (HALF ciclos por semiperiodo de clk_ps2), no un pulso rapido artificial.
// Asi el caso de falla simula un teclado que deja de transmitir a mitad de
// una trama real.
//
// Casos:
//   1. Trama completa a velocidad realista -> NO aborta (sin timeout espurio).
//   2. FALLA DE ENVIO: el teclado manda parte de la trama y se detiene -> el
//      watchdog aborta la trama incompleta (error=1, data_rx=0).
//   3. Recuperacion: una trama valida posterior se recibe normal.
//
// AV = 2250, T_COUNT = 14*AV = 31500 (periodo clk = 20 ns): la trama dispone
// de 31500 ciclos ~ 630 us para completarse.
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

 // Semiperiodo de clk_ps2 en ciclos de clk. Bit PS/2 = 2*HALF ~ AV ciclos,
 // es decir ~12 kHz frente a los 27 MHz de la FPGA (temporizacion realista).
 localparam integer HALF = 1125;   // 2*1125 = 2250 = AV

 // Envia un bit PS/2 a velocidad realista.
 task send_bit;
   input b;
   begin
     data_ps2 = b; clk_ps2 = 1'b1;
     repeat (HALF) @(posedge clk);
     clk_ps2 = 1'b0;              // flanco de bajada -> captura el bit
     repeat (HALF) @(posedge clk);
     clk_ps2 = 1'b1;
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

   // --- Caso 1: trama completa a velocidad realista -> sin error ---
   frame = {1'b1, 1'b1, 8'h5A, 1'b0};  // 0x5A, paridad impar correcta
   for (i = 0; i < 11; i = i + 1)
     send_bit(frame[i]);
   data_ps2 = 1'b1; clk_ps2 = 1'b1;
   repeat (4) @(posedge clk);
   if (data_rx !== 8'h5A || error !== 1'b0)
     $fatal(1, "Caso 1: se esperaba 0x5A sin error (timeout espurio?), hubo 0x%02h err=%b",
            data_rx, error);
   $display("[%0t] OK: trama completa a tiempo, sin timeout espurio (data_rx=0x5A)", $time);

   repeat (HALF) @(posedge clk);

   // --- Caso 2: FALLA DE ENVIO: el teclado manda parte y se detiene ---
   // Envia start + 4 bits de una trama real y luego deja la linea en reposo.
   // El contador de TRAMA, en marcha desde el start, llega a 0 antes de
   // completar los 11 bits, y el watchdog aborta.
   frame = {1'b1, 1'b1, 8'h5A, 1'b0};
   for (i = 0; i < 5; i = i + 1)
     send_bit(frame[i]);
   data_ps2 = 1'b1; clk_ps2 = 1'b1;   // el teclado deja de transmitir

   @(posedge done);
   if (error !== 1'b1)
     $fatal(1, "Caso 2: se esperaba error=1 (aborto por timeout), hubo error=%b", error);
   if (data_rx !== 8'h00)
     $fatal(1, "Caso 2: se esperaba data_rx=0 en el aborto, hubo 0x%02h", data_rx);
   saw_timeout = 1;
   $display("[%0t] OK: falla de envio -> trama incompleta abortada por timeout", $time);

   // --- Caso 3: recuperacion con una trama valida ---
   repeat (HALF) @(posedge clk);
   frame = {1'b1, 1'b1, 8'h5A, 1'b0};
   for (i = 0; i < 11; i = i + 1)
     send_bit(frame[i]);
   data_ps2 = 1'b1; clk_ps2 = 1'b1;
   repeat (4) @(posedge clk);
   if (data_rx !== 8'h5A || error !== 1'b0)
     $fatal(1, "Caso 3: se esperaba 0x5A sin error tras el aborto, hubo 0x%02h err=%b",
            data_rx, error);
   $display("[%0t] OK: recepción válida tras el aborto (data_rx=0x5A)", $time);

   if (!saw_timeout) $fatal(1, "Nunca se observó el timeout por falla de envio");
   $display("PASS: watchdog de timeout por trama (temporizacion realista)");
   $finish;
 end

 initial begin
   $dumpfile("RX_PS2_TIMEOUT_TB.vcd");
   $dumpvars(-1, uut);
   #5000000 $fatal(1, "Tiempo de simulación agotado (no expiró el watchdog)");
 end

endmodule
