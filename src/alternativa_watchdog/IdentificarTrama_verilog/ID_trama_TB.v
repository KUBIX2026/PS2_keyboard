`timescale 1ns / 1ps

//============================================================================
// ID_trama_TB : banco de pruebas del bloque combinacional "Identificar trama".
//
// Flujo id_trama.png: 'ID_trama' es combinacional, cada caso fija data_rx y
// la bandera E0, y revisa las salidas tras un pequeno retardo.
// Expone: is_f0 (0xF0), is_e0 (0xE0), indice (0..7) e idx_valid.
// Con E0=1 las teclas de keypad que colisionan con flechas extendidas NO se
// validan; la excepcion es 0x5A (Enter), valido con y sin E0 para que el
// Enter del keypad (E0 5A) tambien de Start.
//============================================================================
module ID_trama_TB;

  reg  [7:0] data_rx;
  reg        E0;

  wire       is_f0;
  wire       is_e0;
  wire [2:0] indice;
  wire       idx_valid;

  ID_trama uut(
    .data_rx(data_rx), .E0(E0),
    .is_f0(is_f0), .is_e0(is_e0), .indice(indice), .idx_valid(idx_valid)
  );

  integer errores = 0;

  // Aplica un byte con una bandera E0 y comprueba las salidas esperadas.
  task probar;
    input [7:0] b;
    input       e0_in;
    input       exp_f0;
    input       exp_e0;
    input [2:0] exp_idx;
    input       exp_valid;
    begin
      data_rx = b; E0 = e0_in;
      #5;
      $display("[%0t] data_rx=0x%02h E0=%b | is_f0=%b is_e0=%b idx=%0d idx_valid=%b",
               $time, data_rx, E0, is_f0, is_e0, indice, idx_valid);
      if (is_f0 !== exp_f0 || is_e0 !== exp_e0 || idx_valid !== exp_valid ||
          (exp_valid && indice !== exp_idx)) begin
        $display("   ERROR: esperado is_f0=%b is_e0=%b idx=%0d idx_valid=%b",
                 exp_f0, exp_e0, exp_idx, exp_valid);
        errores = errores + 1;
      end
    end
  endtask

  initial begin
    $dumpfile("ID_trama_TB.vcd");
    $dumpvars(-1, uut);

    $display("--- Prefijos ---");
    probar(8'hF0, 1'b0, 1'b1, 1'b0, 3'd0, 1'b0);   // break code
    probar(8'hE0, 1'b0, 1'b0, 1'b1, 3'd0, 1'b0);   // prefijo extendido

    $display("--- Scancodes de control sin E0 (i = 0..7) ---");
    probar(8'h3B, 1'b0, 1'b0, 1'b0, 3'd0, 1'b1);   // A
    probar(8'h42, 1'b0, 1'b0, 1'b0, 3'd1, 1'b1);   // B
    probar(8'h29, 1'b0, 1'b0, 1'b0, 3'd2, 1'b1);   // Select
    probar(8'h5A, 1'b0, 1'b0, 1'b0, 3'd3, 1'b1);   // Start
    probar(8'h1D, 1'b0, 1'b0, 1'b0, 3'd4, 1'b1);   // Up
    probar(8'h1B, 1'b0, 1'b0, 1'b0, 3'd5, 1'b1);   // Down
    probar(8'h1C, 1'b0, 1'b0, 1'b0, 3'd6, 1'b1);   // Left
    probar(8'h23, 1'b0, 1'b0, 1'b0, 3'd7, 1'b1);   // Right

    $display("--- Alias de keypad sin E0 ---");
    probar(8'h75, 1'b0, 1'b0, 1'b0, 3'd0, 1'b1);   // Pad 8 -> A
    probar(8'h72, 1'b0, 1'b0, 1'b0, 3'd4, 1'b1);   // Pad 2 -> Up

    $display("--- Con E0=1: las teclas de keypad que colisionan NO se validan ---");
    probar(8'h75, 1'b1, 1'b0, 1'b0, 3'd0, 1'b0);   // E0 75 (flecha) -> rechazado
    probar(8'h72, 1'b1, 1'b0, 1'b0, 3'd0, 1'b0);   // E0 72 (flecha) -> rechazado
    // Excepcion: 0x5A (Enter) es valido con y sin E0; el Enter del keypad
    // (E0 5A) tambien debe dar Start.
    probar(8'h5A, 1'b1, 1'b0, 1'b0, 3'd3, 1'b1);   // E0 5A -> Start valido

    $display("--- Byte no reconocido (volver) ---");
    probar(8'h99, 1'b0, 1'b0, 1'b0, 3'd0, 1'b0);   // default

    if (errores == 0) $display("PASS: ID_trama con E0");
    else              $display("FALLARON %0d casos", errores);

    #10 $finish;
  end

endmodule
