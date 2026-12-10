`timescale 1ns / 1ps
`define SIMULATION

module RX_PS2_TB;

 reg clk;
 reg rst;
 reg data_ps2;
 reg clk_ps2;
 wire [7:0] data_rx;
 wire       error;
 wire       done;

 RX_PS2 uut( .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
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

   // Envia un bit PS/2: dato estable y flanco de bajada de clk_ps2,
   // la FSM recorre NEG_CLK -> DEC_SH -> POS_CLK -> COMP_BITC.
   task send_bit;
     input b;
     begin
       data_ps2 = b;
       clk_ps2  = 1'b1;
       repeat (4) @ (negedge clk);
       clk_ps2  = 1'b0;      // flanco de bajada -> captura el bit
       repeat (4) @ (negedge clk);
       clk_ps2  = 1'b1;
       repeat (4) @ (posedge clk);
     end
   endtask

   task send_frame;
     input [10:0] bits;
     integer j;
     begin
       repeat (10) @(negedge clk);
       for (j = 0; j < 11; j = j + 1) send_bit(bits[j]);
     end
   endtask

   integer i;
   reg [10:0] frame;    // {stop, parity, data[7:0], start}

   // Monitor: reporta cada dato recibido (flanco de done)
   integer eventos = 0;
   always @(posedge done) begin
     eventos = eventos + 1;
     case (eventos)
       1: if ({error, data_rx} !== {1'b0, 8'h5A}) $fatal(1, "Trama valida");
       2, 3, 4, 5: if ({error, data_rx} !== {1'b1, 8'h00}) $fatal(1, "Trama erronea");
       6: if ({error, data_rx} !== {1'b0, 8'h42}) $fatal(1, "Recuperacion");
       default: $fatal(1, "Pulso done extra");
     endcase
   end

   initial begin : STIMULUS
        #20 rst = 1;
        @ (posedge clk);
        @ (negedge clk);
        rst = 0;

        // --- Caso 1: dato 0x5A con paridad impar correcta ---
        // paridad impar de 0x5A (cuatro unos) = 1
        // La FSM procesa 11 bits: start + 8 datos + paridad + stop
        frame = {1'b1, 1'b1, 8'h5A, 1'b0};
        for (i = 0; i < 11; i = i + 1)
          send_bit(frame[i]);
        @ (posedge clk);


        repeat (4) @ (posedge clk);
        rst = 1;
        @ (posedge clk);
        @ (negedge clk);
        rst = 0;

        // --- Caso 2: dato 0x3C con paridad incorrecta ---
        // paridad impar de 0x3C (cuatro unos) = 1; se envia 0 (mala)
        frame = {1'b1, 1'b0, 8'h3C, 1'b0};
        for (i = 0; i < 11; i = i + 1)
          send_bit(frame[i]);
        @ (posedge clk);

        // Tramas con XOR total cero que fallan por start, stop o ambos.
        send_frame({1'b1, 1'b0, 8'h5A, 1'b1});
        send_frame({1'b0, 1'b0, 8'h5A, 1'b0});
        send_frame({1'b0, 1'b1, 8'h5A, 1'b1});
        send_frame({1'b1, 1'b1, 8'h42, 1'b0});
   end

   initial begin: TEST_CASE
     $dumpfile("RX_PS2_TB.vcd");
     $dumpvars(-1, uut);
     #20000;
     if (eventos != 6) $fatal(1, "Faltan eventos RX");
     $display("PASS: RX_PS2");
     $finish;
   end
endmodule
