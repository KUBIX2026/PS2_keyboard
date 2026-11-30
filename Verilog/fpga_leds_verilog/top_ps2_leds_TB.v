`timescale 1ns / 1ps

module top_ps2_leds_TB;

  reg clk27 = 1'b0;
  reg rst_n = 1'b0;
  reg ps2_clk = 1'b1;
  reg ps2_dat = 1'b1;
  wire [5:0] led_n;

  top_ps2_leds uut(
    .clk27(clk27), .rst_n(rst_n), .ps2_clk(ps2_clk), .ps2_dat(ps2_dat),
    .led_n(led_n)
  );

  always #18 clk27 = ~clk27;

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

  task verificar;
    input [7:0] botones;
    input [5:0] leds;
    begin
      repeat (40) @(negedge clk27);
      if (uut.out_RX !== botones || led_n !== ~leds)
        $fatal(1, "Esperado NES=%02h LED=%06b, recibido NES=%02h LED=%06b",
               botones, leds, uut.out_RX, ~led_n);
    end
  endtask

  task probar_boton;
    input [7:0] codigo;
    input [7:0] botones;
    input [5:0] leds;
    begin
      enviar_byte(codigo, 1'b0);
      verificar(botones, leds);
      enviar_byte(8'hF0, 1'b0);
      verificar(botones, leds);
      enviar_byte(codigo, 1'b0);
      verificar(8'h00, 6'b000000);
    end
  endtask

  initial begin
    $dumpfile("top_ps2_leds_TB.vcd");
    $dumpvars(0, uut);

    repeat (4) @(negedge clk27);
    rst_n = 1'b1;
    verificar(8'h00, 6'b000000);

    probar_boton(8'h3B, 8'h01, 6'b000011); // A
    probar_boton(8'h42, 8'h02, 6'b110000); // B
    probar_boton(8'h29, 8'h04, 6'b100000); // Select
    probar_boton(8'h5A, 8'h08, 6'b010000); // Start
    probar_boton(8'h1D, 8'h10, 6'b000100); // Up
    probar_boton(8'h1B, 8'h20, 6'b001000); // Down
    probar_boton(8'h1C, 8'h40, 6'b000001); // Left
    probar_boton(8'h23, 8'h80, 6'b000010); // Right

    // Si A se suelta mientras Right se mantiene, LED2 sigue encendido.
    enviar_byte(8'h3B, 1'b0);
    enviar_byte(8'h23, 1'b0);
    verificar(8'h81, 6'b000011);
    enviar_byte(8'hF0, 1'b0);
    enviar_byte(8'h3B, 1'b0);
    verificar(8'h80, 6'b000010);

    enviar_byte(8'h1D, 1'b1);
    verificar(8'h80, 6'b000010);
    enviar_byte(8'h72, 1'b0); // Scancode alternativo de Up.
    verificar(8'h90, 6'b000110);

    rst_n = 1'b0;
    verificar(8'h00, 6'b000000);
    $display("PASS: el demo refleja out_RX de PS2_FLUJO");
    $finish;
  end

  initial begin
    #1000000;
    $fatal(1, "Tiempo de simulacion agotado");
  end

endmodule
