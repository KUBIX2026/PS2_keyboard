`timescale 1ns / 1ps
//============================================================================
// perip_ps2_TB : banco de pruebas del envoltorio MMIO del teclado PS/2.
//
// Verifica la integracion a nivel de BUS (sin CPU real): estimula las lineas
// fisicas PS/2 con tramas de scancodes y comprueba que la CPU, al leer los
// registros PS2_BUTTONS (0x00) y PS2_STATUS (0x04), obtiene por d_out el
// estado correcto de los botones.
//
// El envio de tramas PS/2 reutiliza el metodo de PS2_FLUJO_TB.v.
//============================================================================
module perip_ps2_TB;

  // ------------------------- Bus de la CPU (estimulo) ----------------------
  reg         clk = 1'b0;
  reg         reset = 1'b1;
  reg  [15:0] d_in = 16'h0000;
  reg         cs = 1'b0;
  reg  [4:0]  addr = 5'h00;
  reg         rd = 1'b0;
  reg         wr = 1'b0;
  wire [31:0] d_out;

  // ---------------------------- Lineas PS/2 --------------------------------
  reg         clk_ps2  = 1'b1;
  reg         data_ps2 = 1'b1;

  peripheral_ps2 uut(
    .clk(clk),
    .reset(reset),
    .d_in(d_in),
    .cs(cs),
    .addr(addr),
    .rd(rd),
    .wr(wr),
    .d_out(d_out),
    .clk_ps2(clk_ps2),
    .data_ps2(data_ps2)
  );

  always #5 clk = ~clk;

  // ---------------- Envio de una trama PS/2 (igual que PS2_FLUJO_TB) -------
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
      // {parada=1, paridad impar, dato[7:0], inicio=0}
      trama = {1'b1, (~^dato), dato, 1'b0};
      for (k = 0; k < 11; k = k + 1)
        enviar_bit(trama[k]);
      data_ps2 = 1'b1;
    end
  endtask

  // -------------------- Lectura por el bus de la CPU -----------------------
  task bus_read;
    input  [4:0]  offset;
    output [31:0] value;
    begin
      // Presentar la direccion durante UN ciclo de reloj. El MUX de lectura
      // es sincrono: d_out toma el valor del registro en el posedge mientras
      // cs/addr estan activos, por eso se muestrea justo despues de ese flanco.
      @(negedge clk);
      cs = 1'b1; rd = 1'b1; wr = 1'b0; addr = offset;
      @(posedge clk);          // flanco en el que d_out captura el registro
      @(negedge clk);          // d_out ya estable
      value = d_out;
      cs = 1'b0; rd = 1'b0; addr = 5'h00;
    end
  endtask

  task verificar_botones;
    input [7:0] esperado;
    input [8*48-1:0] caso;
    reg [31:0] v;
    begin
      bus_read(5'h00, v);      // PS2_BUTTONS
      if (v[7:0] !== esperado)
        $fatal(1, "%0s: botones esperados %02h, leidos %02h", caso, esperado, v[7:0]);
    end
  endtask

  reg [31:0] st;

  initial begin
    $dumpfile("perip_ps2_TB.vcd");
    $dumpvars(0, perip_ps2_TB);

    // Reset
    repeat (4) @(negedge clk);
    reset = 1'b0;
    verificar_botones(8'h00, "Reset: sin botones");

    // Presionar A (scancode 0x3B) -> out_RX[0] = 1
    enviar_byte(8'h3B);
    repeat (40) @(negedge clk);
    verificar_botones(8'h01, "Presionar A");

    // Comprobar data_ready = 1 y que la lectura lo limpia
    bus_read(5'h04, st);
    if (st[0] !== 1'b1)
      $fatal(1, "PS2_STATUS debe indicar data_ready tras un byte nuevo");
    bus_read(5'h04, st);
    if (st[0] !== 1'b0)
      $fatal(1, "PS2_STATUS debe limpiarse tras leerlo");

    // Presionar Start (scancode 0x5A) -> out_RX[3] = 1 (ademas de A)
    enviar_byte(8'h5A);
    repeat (40) @(negedge clk);
    verificar_botones(8'h09, "Presionar Start (A+Start)");

    // Soltar A: break 0xF0 seguido de 0x3B -> out_RX[0] = 0
    enviar_byte(8'hF0);
    enviar_byte(8'h3B);
    repeat (40) @(negedge clk);
    verificar_botones(8'h08, "Soltar A (queda Start)");

    $display("PASS: integracion MMIO del teclado PS/2");
    $finish;
  end

  initial begin
    #500000;
    $fatal(1, "Tiempo de simulacion agotado");
  end

endmodule
