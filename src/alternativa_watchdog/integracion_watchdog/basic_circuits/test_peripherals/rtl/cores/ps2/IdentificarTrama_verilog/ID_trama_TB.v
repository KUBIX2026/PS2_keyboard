`timescale 1ns / 1ps

//============================================================================
// ID_trama_TB : tabla completa (sin E0 / con E0) con verificacion automatica.
//============================================================================
module ID_trama_TB;

  reg  [7:0] data_rx;
  reg        E0;
  wire       is_f0, is_e0, idx_valid;
  wire [2:0] indice;
  integer    fallas = 0;

  ID_trama uut(.data_rx(data_rx), .E0(E0), .is_f0(is_f0), .is_e0(is_e0),
               .indice(indice), .idx_valid(idx_valid));

  // esperado: i (0..7), -1 = sin tecla, -2 = prefijo F0, -3 = prefijo E0
  task probar;
    input [7:0] b;
    input       e0;
    input integer esperado;
    reg ok;
    begin
      data_rx = b; E0 = e0; #5;
      case (esperado)
        -2:      ok = is_f0 && !is_e0 && !idx_valid;
        -3:      ok = !is_f0 && is_e0 && !idx_valid;
        -1:      ok = !is_f0 && !is_e0 && !idx_valid;
        default: ok = !is_f0 && !is_e0 && idx_valid && (indice == esperado[2:0]);
      endcase
      if (ok !== 1'b1) begin
        fallas = fallas + 1;
        $display("FALLA: data=%02h E0=%b -> f0=%b e0=%b valid=%b i=%0d (esperado %0d)",
                 b, e0, is_f0, is_e0, idx_valid, indice, esperado);
      end
    end
  endtask

  integer b;
  initial begin
    $dumpfile("ID_trama_TB.vcd");
    $dumpvars(-1, uut);

    // prefijos (con cualquier valor de E0)
    probar(8'hF0, 0, -2);  probar(8'hF0, 1, -2);
    probar(8'hE0, 0, -3);  probar(8'hE0, 1, -3);

    // principales: planas, excepto Enter
    probar(8'h3B,0,0); probar(8'h42,0,1); probar(8'h06,0,1); probar(8'h29,0,2);
    probar(8'h5A,0,3); probar(8'h1D,0,4); probar(8'h1B,0,5); probar(8'h1C,0,6);
    probar(8'h23,0,7);
    probar(8'h3B,1,-1); probar(8'h42,1,-1); probar(8'h06,1,-1); probar(8'h29,1,-1);
    probar(8'h5A,1,3); probar(8'h1D,1,-1); probar(8'h1B,1,-1); probar(8'h1C,1,-1);
    probar(8'h23,1,-1);                         // E0 23 = Mute

    // alias: codigos planos del pad
    probar(8'h75,0,0); probar(8'h70,0,2); probar(8'h72,0,4);
    probar(8'h7A,0,5); probar(8'h71,0,6); probar(8'h74,0,7);
    probar(8'h75,1,-1); probar(8'h70,1,-1); probar(8'h72,1,-1);
    probar(8'h7A,1,-1); probar(8'h71,1,-1); probar(8'h74,1,-1);   // extendidos: sin efecto

    // desconocidos
    probar(8'h99,0,-1); probar(8'h99,1,-1); probar(8'h12,0,-1); probar(8'h00,1,-1);

    if (fallas == 0) $display("PASS: ID_trama (tabla con/sin E0)");
    else             $fatal(1, "FALLAS: %0d", fallas);
    #10 $finish;
  end

endmodule
