`timescale 1ns / 1ps
//============================================================================
// SOC_ps2_TB : banco de pruebas de integracion CPU femtoRV32 + teclado PS/2.
//
// Ejercita el camino COMPLETO: CPU real (FemtoRV32) -> decodificador -> MUX ->
// periferico PS/2. El firmware (firmware.hex, generado por asm_gen.py) hace:
//
//     lui  a0, 0x00430      ; a0 = PS2_BASE
//   loop:
//     lw   a1, 0(a0)        ; a1 = MEM[PS2_BUTTONS]  (lectura MMIO)
//     sw   a1, 64(x0)       ; MEM[16] = a1           (guarda en RAM)
//     j    loop
//
// El TB presiona teclas en la linea PS/2 y comprueba que la palabra de RAM en
// la direccion 0x40 (word 16) refleja el estado de los botones que la CPU
// leyo del periferico. Eso prueba que el decodificador 0x0043 y el MUX de
// lectura funcionan con la CPU real.
//
// La CPU y la RAM provienen de femtoRV/ (solo lectura); se pasan como fuentes
// al simulador (ver Makefile). bram hace $readmemh("./firmware.hex").
//============================================================================
module SOC_ps2_TB;

  reg clk = 1'b0;
  reg resetn = 1'b0;          // activo en bajo: 0 = en reset
  reg clk_ps2  = 1'b1;
  reg data_ps2 = 1'b1;

  SOC_ps2 uut(
    .clk(clk),
    .resetn(resetn),
    .clk_ps2(clk_ps2),
    .data_ps2(data_ps2)
  );

  always #5 clk = ~clk;        // reloj de 100 MHz en simulacion

  // ----------- Envio de tramas PS/2 (igual que PS2_FLUJO_TB) --------------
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
      trama = {1'b1, (~^dato), dato, 1'b0};   // parada, paridad impar, dato, inicio
      for (k = 0; k < 11; k = k + 1)
        enviar_bit(trama[k]);
      data_ps2 = 1'b1;
    end
  endtask

  // Palabra de RAM que el firmware actualiza (word 16 = 0x40). Acceso
  // jerarquico a la BRAM instanciada dentro del SOC.
  reg [31:0] ram_val;

  task comprobar_ram;
    input [7:0] esperado;
    input [8*48-1:0] caso;
    begin
      // Dar tiempo a la CPU a ejecutar varias vueltas del lazo lw/sw.
      repeat (400) @(negedge clk);
      ram_val = uut.RAM.MEM[16];
      if (ram_val[7:0] !== esperado)
        $fatal(1, "%0s: RAM[16]=%02h, esperado %02h", caso, ram_val[7:0], esperado);
      else
        $display("OK %0s: RAM[16]=%02h", caso, ram_val[7:0]);
    end
  endtask

  initial begin
    $dumpfile("SOC_ps2_TB.vcd");
    $dumpvars(0, SOC_ps2_TB);

    // Secuencia de reset del SOC.
    resetn = 1'b0;
    repeat (8) @(negedge clk);
    resetn = 1'b1;

    // Sin teclas: la CPU debe leer 0x00.
    comprobar_ram(8'h00, "Reset: sin botones");

    // Presionar A (0x3B) -> boton 0.
    enviar_byte(8'h3B);
    comprobar_ram(8'h01, "CPU lee A presionado");

    // Presionar Start (0x5A) -> boton 3 (A sigue presionado).
    enviar_byte(8'h5A);
    comprobar_ram(8'h09, "CPU lee A+Start");

    // Soltar A: break 0xF0 + 0x3B.
    enviar_byte(8'hF0);
    enviar_byte(8'h3B);
    comprobar_ram(8'h08, "CPU lee solo Start tras soltar A");

    $display("PASS: integracion CPU femtoRV32 + teclado PS/2");
    $finish;
  end

  initial begin
    #2000000;
    $fatal(1, "Tiempo de simulacion agotado");
  end

endmodule
