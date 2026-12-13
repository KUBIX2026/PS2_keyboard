`timescale 1ns / 1ps

module PS2_FLUJO_TB;

  reg clk = 1'b0;
  reg rst = 1'b1;
  reg data_ps2 = 1'b1;
  reg clk_ps2 = 1'b1;
  wire [7:0] out_RX;
  wire count_done;

  PS2_FLUJO uut(
    .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .out_RX(out_RX), .count_done(count_done)
  );

  parameter PERIOD = 10;
  parameter real DUTY_CYCLE = 0.5;
  parameter OFFSET = 0;
  initial begin
    #OFFSET;
    forever begin
      clk = 0;
      #(PERIOD * (1.0 - DUTY_CYCLE)) clk = 1;
      #(PERIOD * DUTY_CYCLE);
    end
  end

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

  task enviar_trama;
    input [7:0] dato;
    input inicio;
    input error_paridad;
    input parada;
    reg [10:0] trama;
    integer k;
    begin
      trama = {parada, ((~^dato) ^ error_paridad), dato, inicio};
      for (k = 0; k < 11; k = k + 1)
        enviar_bit(trama[k]);
      data_ps2 = 1'b1;
    end
  endtask

  task enviar_byte;
    input [7:0] dato;
    begin
      enviar_trama(dato, 1'b0, 1'b0, 1'b1);
    end
  endtask

  task verificar;
    input [7:0] esperado;
    input [8*52-1:0] caso;
    begin
      repeat (40) @(negedge clk);
      if (out_RX !== esperado)
        $fatal(1, "%0s: esperado %02h, recibido %02h", caso, esperado, out_RX);
    end
  endtask

  // Tecla plana (sin E0): make = dato ; break = F0 dato.
  task verificar_plano;
    input [7:0] dato;
    input [7:0] mascara;
    begin
      enviar_byte(dato);
      verificar(mascara, "Tecla plana: make");
      enviar_byte(8'hF0);
      enviar_byte(dato);
      verificar(8'h00, "Tecla plana: break");
    end
  endtask

  // Tecla extendida: make = E0 dato ; break = E0 F0 dato.
  task verificar_ext;
    input [7:0] dato;
    input [7:0] mascara;
    begin
      enviar_byte(8'hE0);
      enviar_byte(dato);
      verificar(mascara, "Tecla extendida: make");
      enviar_byte(8'hE0);
      enviar_byte(8'hF0);
      enviar_byte(dato);
      verificar(8'h00, "Tecla extendida: break (E0 sobrevive a F0)");
    end
  endtask

  // Monitor: el nivel interno de IRQ de trama dura 30 ciclos, count_done
  // es su pulso de 1 ciclo, F0 se conserva y CLEAN limpia F0, E0, done_t.
  wire F0 = uut.u_datapath.F0;
  wire E0 = uut.u_datapath.E0;
  integer ciclos_done = 0;
  reg f0_aplicado;
  reg vio_done;

  always @(posedge clk) begin
    if (rst) begin
      ciclos_done = 0;
      f0_aplicado = 1'b0;
      vio_done    = 1'b0;
    end else if (uut.wr_out) begin
      f0_aplicado = F0;
    end else if (uut.irq_level) begin
      if (F0 !== f0_aplicado)
        $fatal(1, "F0 debe conservarse durante DONE");
      ciclos_done = ciclos_done + 1;
      vio_done    = 1'b1;
    end else if (uut.clean) begin
      if (vio_done && ciclos_done != 30)
        $fatal(1, "DONE: se esperaban 30 incrementos, hubo %0d", ciclos_done);
      ciclos_done = 0;
      vio_done    = 1'b0;
      #1;
      if (F0 !== 1'b0 || E0 !== 1'b0 || uut.u_datapath.count_done_reg !== 5'd0)
        $fatal(1, "CLEAN debe limpiar F0, E0 y done_t");
    end
  end

  // Comprueba desde los pines del top que la IRQ acompana al dato y
  // que prefijos, errores y codigos desconocidos no generan avisos.
  integer avisos = 0;
  reg irq_anterior = 0;
  reg [7:0] dato_irq;
  always @(negedge clk) begin
    if (count_done && !irq_anterior) begin
      avisos = avisos + 1;
      dato_irq = out_RX;
    end
    if (count_done && out_RX !== dato_irq)
      $fatal(1, "out_RX cambio durante la IRQ");
    irq_anterior = count_done;
  end

  initial begin
    $dumpfile("PS2_FLUJO_TB.vcd");
    $dumpvars(0, uut);

    repeat (4) @(negedge clk);
    rst = 1'b0;
    verificar(8'h00, "Reset");

    // Todos los botones (teclas principales) y acumulacion de pulsaciones.
    enviar_byte(8'h3B);
    verificar(8'h01, "Indice cero");
    enviar_byte(8'h42);
    enviar_byte(8'h29);
    enviar_byte(8'h5A);
    enviar_byte(8'h1D);
    enviar_byte(8'h1B);
    enviar_byte(8'h1C);
    enviar_byte(8'h23);
    verificar(8'hFF, "Ocho teclas presionadas");

    enviar_byte(8'hF0);
    verificar(8'hFF, "F0 solo conserva la salida");
    enviar_byte(8'h3B);
    verificar(8'hFE, "F0 y scancode: suelta solo A");
    enviar_byte(8'hF0);
    enviar_byte(8'h00);
    enviar_byte(8'h3B);
    verificar(8'hFF, "Codigo desconocido consume F0");

    // Una trama con ERROR limpia F0/E0 (flujo: Error = Si -> clean).
    enviar_byte(8'hF0);
    enviar_trama(8'h42, 0, 1, 1);
    repeat (2710) @(negedge clk);
    verificar(8'hFF, "Paridad invalida");
    enviar_byte(8'h42);
    verificar(8'hFF, "El error consumio F0");
    enviar_byte(8'hF0);
    enviar_trama(8'h42, 0, 0, 0);
    repeat (2710) @(negedge clk);
    verificar(8'hFF, "Error en parada cambia el XOR");
    enviar_byte(8'hF0);
    enviar_byte(8'h42);
    verificar(8'hFD, "Break valido");
    enviar_trama(8'h42, 1, 0, 1);
    verificar(8'hFD, "Error en inicio cambia el XOR");
    rst = 1'b1;
    repeat (4) @(negedge clk);
    rst = 1'b0;
    verificar(8'h00, "Reset con botones activos");

    // Alias plano: F2 (0x06) -> B.
    verificar_plano(8'h06, 8'h02);

    verificar_plano(8'h75, 8'h01);
    verificar_plano(8'h70, 8'h04);
    verificar_plano(8'h72, 8'h10);
    verificar_plano(8'h7A, 8'h20);
    verificar_plano(8'h71, 8'h40);
    verificar_plano(8'h74, 8'h80);
    verificar_ext(8'h5A, 8'h08);
    enviar_byte(8'hE0);
    enviar_byte(8'h74);
    verificar(8'h00, "E0 74 es ajeno al pad");
    rst = 1;
    repeat (4) @(negedge clk);
    rst = 0;
    avisos = 0;
    enviar_byte(8'hE0);
    enviar_byte(8'h12);
    enviar_trama(8'h3B, 0, 1, 1);
    repeat (2710) @(negedge clk);
    verificar(0, "Descartar desconocido y error");
    if (avisos != 0) $fatal(1, "IRQ espuria");
    enviar_byte(8'h75);
    verificar(1, "Primer aviso");
    if (avisos != 1 || dato_irq !== 1) $fatal(1, "IRQ make");
    enviar_byte(8'hF0);
    enviar_byte(8'h75);
    verificar(0, "Segundo aviso");
    if (avisos != 2 || dato_irq !== 0) $fatal(1, "IRQ break");
    $display("PASS: flujo completo PS/2 -> NES (con E0)");
    $finish;
  end

  initial begin
    #3000000;
    $fatal(1, "Tiempo de simulacion agotado");
  end

endmodule
