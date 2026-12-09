`timescale 1ns / 1ps
`define SIMULATION

//============================================================================
// RX_PS2_TB : receptor PS/2 bit a bit.
//
//   1. Tramas validas e invalidas (paridad, inicio, parada) y recuperacion.
//   2. Un bit que tarda demasiado (CLK en bajo / en alto) corta la trama EN
//      ESE INSTANTE (error=1, data_rx=0) y no hay eventos extra aunque el
//      teclado siga enviando el resto de la trama (sin desfase).
//   3. Tras el corte, la recepcion solo se re-arma con el bus en reposo
//      (CLK=1 y DATA=1 durante AV ciclos).
//   4. Tramas seguidas con hueco minimo: el bus listo no pierde tramas.
//
//   AV = 40 (tiempos comprimidos): limite por bit y reposo = 40 ciclos.
//============================================================================
module RX_PS2_TB;

 parameter AV = 40;

 reg clk;
 reg rst;
 reg data_ps2;
 reg clk_ps2;
 wire [7:0] data_rx;
 wire       error;
 wire       done;

 RX_PS2 #(.AV(AV)) uut( .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
             .data_rx(data_rx), .error(error), .done(done) );

   parameter PERIOD          = 20;
   parameter real DUTY_CYCLE = 0.5;
   parameter OFFSET          = 0;

   initial  begin  // Process for clk
     #OFFSET;
     forever
       begin
         clk = 1'b0;
         #(PERIOD-(PERIOD*DUTY_CYCLE)) clk = 1'b1;
         #(PERIOD*DUTY_CYCLE);
       end
   end

   initial begin // valores iniciales
      rst = 0; data_ps2 = 1; clk_ps2 = 1;
   end

   //-------------------------------------------------------------------------
   // Estimulo. Cada bit: dato estable, flanco de bajada (captura) y subida.
   //-------------------------------------------------------------------------
   task idle; input integer n; begin
     data_ps2 = 1'b1; clk_ps2 = 1'b1; repeat (n) @(negedge clk);
   end endtask

   task send_bit; input b; begin
     data_ps2 = b;  clk_ps2 = 1'b1; repeat (4) @(negedge clk);
     clk_ps2  = 1'b0;               repeat (4) @(negedge clk);
     clk_ps2  = 1'b1;               repeat (4) @(negedge clk);
   end endtask

   integer t_stall;   // instante en que empieza la fase atascada

   // CLK en bajo durante 'n' ciclos (bit que tarda demasiado, fase baja).
   task send_bit_slow_low; input b; input integer n; begin
     data_ps2 = b;  clk_ps2 = 1'b1; repeat (4) @(negedge clk);
     clk_ps2  = 1'b0;               t_stall = $time;
                                    repeat (n) @(negedge clk);
     clk_ps2  = 1'b1;               repeat (4) @(negedge clk);
   end endtask

   // CLK en alto durante 'n' ciclos tras el flanco de subida (fase alta).
   task send_bit_slow_high; input b; input integer n; begin
     data_ps2 = b;  clk_ps2 = 1'b1; repeat (4) @(negedge clk);
     clk_ps2  = 1'b0;               repeat (4) @(negedge clk);
     clk_ps2  = 1'b1;               t_stall = $time;
                                    repeat (n) @(negedge clk);
   end endtask

   function [10:0] mk; input [7:0] v; input bad_par; begin
     mk = {1'b1, (~^v) ^ bad_par, v, 1'b0};
   end endfunction

   task send_frame; input [10:0] bits; integer j; begin
     for (j = 0; j < 11; j = j + 1) send_bit(bits[j]);
     data_ps2 = 1'b1;
   end endtask

   // Trama a la que le "tarda" el bit k (kind 0: fase baja, 1: fase alta).
   // Tras el atasco el teclado sigue enviando el resto de la trama.
   task send_frame_stall; input [10:0] bits; input integer k; input integer kind;
     integer j; begin
     for (j = 0; j < 11; j = j + 1) begin
       if (j == k) begin
         if (kind == 0) send_bit_slow_low (bits[j], 3*AV);
         else           send_bit_slow_high(bits[j], 3*AV);
       end else send_bit(bits[j]);
     end
     data_ps2 = 1'b1;
   end endtask

   //-------------------------------------------------------------------------
   // Registro de eventos (pulso done): error y dato.
   //-------------------------------------------------------------------------
   integer n_ev = 0;
   reg        ev_err [0:31];
   reg [7:0]  ev_dat [0:31];
   integer    ev_t   [0:31];
   always @(posedge clk) if (done) begin
     ev_err[n_ev] = error;
     ev_dat[n_ev] = data_rx;
     ev_t[n_ev]   = $time;
     n_ev = n_ev + 1;
   end

   integer fails = 0;
   task expect_ev; input integer idx; input e; input [7:0] d; input [8*40-1:0] msg; begin
     if (idx >= n_ev) begin
       fails = fails + 1; $display("FALLA %0s: falta el evento %0d", msg, idx);
     end else if (ev_err[idx] !== e || ev_dat[idx] !== d) begin
       fails = fails + 1;
       $display("FALLA %0s: evento %0d = {err=%b, %02h}, esperado {err=%b, %02h}",
                msg, idx, ev_err[idx], ev_dat[idx], e, d);
     end
   end endtask

   integer base;
   integer lat;      // ciclos entre el inicio del atasco y el aborto
   initial begin : STIMULUS
        #20 rst = 1;
        @ (posedge clk);
        @ (negedge clk);
        rst = 0;
        idle(10);

        // --- 0-5: tramas validas e invalidas y recuperacion --------------
        send_frame(mk(8'h5A, 0));                          idle(10);   // ev0 ok
        send_frame(mk(8'h3C, 1));                          idle(10);   // ev1 paridad
        send_frame({1'b1, 1'b0, 8'h5A, 1'b1});             idle(10);   // ev2 inicio
        send_frame({1'b0, 1'b0, 8'h5A, 1'b0});             idle(10);   // ev3 parada
        send_frame({1'b0, 1'b1, 8'h5A, 1'b1});             idle(10);   // ev4 ambos
        send_frame(mk(8'h42, 0));                          idle(10);   // ev5 ok

        // --- 6: bit lento en fase BAJA (bit 5): corte inmediato -----------
        base = n_ev;
        send_frame_stall(mk(8'h1C, 0), 5, 0);
        idle(3*AV);
        lat = (ev_t[base] - t_stall) / PERIOD;
        if (lat > AV + 12) begin
          fails = fails + 1; $display("FALLA corte tardio (CLK bajo): %0d ciclos > %0d", lat, AV + 12);
        end
        send_frame(mk(8'h23, 0));                          idle(10);   // ev7 ok

        // --- 8: bit lento en fase ALTA (bit 3) ----------------------------
        base = n_ev;
        send_frame_stall(mk(8'h1B, 0), 3, 1);   // bit 3 = 0: el bus no parece en reposo
        idle(3*AV);
        lat = (ev_t[base] - t_stall) / PERIOD;
        if (lat > AV + 12) begin
          fails = fails + 1; $display("FALLA corte tardio (CLK alto): %0d ciclos > %0d", lat, AV + 12);
        end
        send_frame(mk(8'h5A, 0));                          idle(10);   // ev9 ok

        // --- 10: tras el corte NO se re-arma sin reposo --------------------
        // El teclado "muere" tras el bit 5; la trama siguiente llega con solo
        // 10 ciclos de hueco (< AV): se ignora. Con reposo >= AV se recibe.
        begin : muere
          integer j; reg [10:0] t; t = mk(8'h1B, 0);
          for (j = 0; j < 5; j = j + 1) send_bit(t[j]);
          send_bit_slow_low(t[5], 3*AV);      // aborta (ev10)
        end
        idle(10);
        send_frame(mk(8'h42, 0));                          idle(10);   // ignorada
        idle(3*AV);
        send_frame(mk(8'h42, 0));                          idle(10);   // ev11 ok

        // --- 12-13: dos tramas con hueco minimo (bus listo en pocos ciclos)
        send_frame(mk(8'h11, 0)); idle(6);
        send_frame(mk(8'h12, 0)); idle(10);

        // --- 14: reset a mitad de trama: se limpia y se recibe la siguiente
        begin : rst_mid
          integer j; reg [10:0] t; t = mk(8'h2B, 0);
          for (j = 0; j < 4; j = j + 1) send_bit(t[j]);
          rst = 1; @(negedge clk); @(negedge clk); rst = 0;
          idle(3*AV);
        end
        send_frame(mk(8'h4D, 0));                          idle(10);   // ev14 ok

        // --- 15+: limite conocido. CLK en alto con DATA=1 durante >= AV ciclos
        // es indistinguible del reposo del bus: tras el corte se re-arma y el
        // resto de la trama se interpreta como una trama nueva (invalida).
        // Solo se exige que el primer evento sea el corte y que la recepcion
        // se recupere con la siguiente trama.
        base = n_ev;
        send_frame_stall(mk(8'h1D, 0), 3, 1);  // bit 3 = 1
        idle(3*AV);
        send_frame(mk(8'h4E, 0));                          idle(10);
        if (n_ev <= base || ev_err[base] !== 1'b1) begin
          fails = fails + 1; $display("FALLA: el atasco con DATA=1 no se reporto como error");
        end
        if (ev_err[n_ev-1] !== 1'b0 || ev_dat[n_ev-1] !== 8'h4E) begin
          fails = fails + 1; $display("FALLA: no se recupero tras el atasco con DATA=1");
        end

        // --- verificacion del registro de eventos --------------------------
        expect_ev(0,  1'b0, 8'h5A, "trama valida 5A");
        expect_ev(1,  1'b1, 8'h00, "paridad invalida");
        expect_ev(2,  1'b1, 8'h00, "error de inicio");
        expect_ev(3,  1'b1, 8'h00, "error de parada");
        expect_ev(4,  1'b1, 8'h00, "inicio y parada");
        expect_ev(5,  1'b0, 8'h42, "recuperacion 42");
        expect_ev(6,  1'b1, 8'h00, "bit lento (CLK bajo)");
        expect_ev(7,  1'b0, 8'h23, "tras corte: trama 23");
        expect_ev(8,  1'b1, 8'h00, "bit lento (CLK alto)");
        expect_ev(9,  1'b0, 8'h5A, "tras corte: trama 5A");
        expect_ev(10, 1'b1, 8'h00, "corte del teclado que muere");
        expect_ev(11, 1'b0, 8'h42, "re-armado con reposo");
        expect_ev(12, 1'b0, 8'h11, "hueco minimo 1");
        expect_ev(13, 1'b0, 8'h12, "hueco minimo 2");
        expect_ev(14, 1'b0, 8'h4D, "tras reset a mitad de trama");
        if (base !== 15) begin
          fails = fails + 1; $display("FALLA: %0d eventos antes del caso limite (esperados 15)", base);
        end

        if (fails == 0) $display("PASS: RX_PS2 (bit a bit, bus listo, corte por timeout)");
        else            $fatal(1, "FALLAS RX_PS2: %0d", fails);
        $finish;
   end

   initial begin: WATCHDOG_TB
     $dumpfile("RX_PS2_TB.vcd");
     $dumpvars(-1, uut);
     #5000000;
     $fatal(1, "Tiempo de simulacion agotado");
   end
endmodule
