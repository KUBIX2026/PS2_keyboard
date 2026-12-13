//============================================================================
// ID_trama : Identificar trama (bloque COMBINACIONAL)
//
// Implementa el flujo de id_trama.png: un "switch case grande" combinacional
// con prefijos F0 (break) y E0 (teclas extendidas):
//
//     Entrada: data_RX y la bandera E0 (estado del flujo).
//       data_RX == 0xF0 ?            -> is_f0 = 1  (-> Recepcion)
//       data_RX == 0xE0 ?            -> is_e0 = 1  (-> Recepcion)
//       data_RX == 0x3B|0x75 && !E0  -> i = 0
//       data_RX == 0x42|0x06 && !E0  -> i = 1
//       data_RX == 0x29|0x70 && !E0  -> i = 2
//       data_RX == 0x5A       (&& !E0) -> i = 3
//       data_RX == 0x1D|0x72 && !E0  -> i = 4
//       data_RX == 0x1B|0x7A && !E0  -> i = 5
//       data_RX == 0x1C|0x71 && !E0  -> i = 6
//       data_RX == 0x23|0x74 && !E0  -> i = 7
//       en cualquier otro caso       -> "volver" (sin accion)
//
// La condicion !E0 evita que una tecla EXTENDIDA (p. ej. una flecha enviada
// como 0xE0 0x75) active por error el boton del keypad que comparte el mismo
// segundo byte (0x75). El estado E0 persistente lo guarda el datapath del
// flujo (bloque SALIDA_NES), igual que F0; aqui solo se detecta is_e0 y se
// usa la bandera E0 ya acumulada.
//
//   - is_f0     : 1 cuando llega el break code 0xF0.
//   - is_e0     : 1 cuando llega el prefijo extendido 0xE0.
//   - indice    : indice de tecla de control (0..7).
//   - idx_valid : 1 si 'indice' es valido; 0 si no se decodifico un boton.
//============================================================================
module ID_trama(
  input  [7:0] data_rx,   // byte recibido del RX_PS2
  input        E0,        // bandera extendida acumulada (del datapath del flujo)

  output reg       is_f0,     // 1 => break code (0xF0) -> Recepcion
  output reg       is_e0,     // 1 => prefijo extendido (0xE0) -> Recepcion
  output reg [2:0] indice,    // indice de tecla de control (0..7), valido si idx_valid
  output reg       idx_valid  // 1 => 'indice' valido
);

  always @(*) begin
    // --- Valores por defecto: sin boton reconocido ---
    is_f0     = 1'b0;
    is_e0     = 1'b0;
    indice    = 3'd0;    // sin significado mientras idx_valid = 0
    idx_valid = 1'b0;

    // --- Switch case grande (tal como el diagrama id_trama.png) ---
    case (data_rx)
      8'hF0: begin
        is_f0 = 1'b1;                                // Break code -> Recepcion
      end

      8'hE0: begin
        is_e0 = 1'b1;                                // Prefijo extendido -> Recepcion
      end

      8'h3B, 8'h75: begin
        indice = 3'd0; idx_valid = ~E0;              // A      / Pad 8
      end
      8'h42, 8'h06: begin
        indice = 3'd1; idx_valid = ~E0;              // B      / Pad F2
      end
      8'h29, 8'h70: begin
        indice = 3'd2; idx_valid = ~E0;              // Select / Pad 0
      end
      8'h5A: begin
        indice = 3'd3; idx_valid = 1'b1;              // Start (Enter)
      end
      8'h1D, 8'h72: begin
        indice = 3'd4; idx_valid = ~E0;              // Up    / Pad 2
      end
      8'h1B, 8'h7A: begin
        indice = 3'd5; idx_valid = ~E0;              // Down  / Pad 3
      end
      8'h1C, 8'h71: begin
        indice = 3'd6; idx_valid = ~E0;              // Left  / Pad .
      end
      8'h23, 8'h74: begin
        indice = 3'd7; idx_valid = ~E0;              // Right / Pad 6
      end

      default: begin
        // "volver" -> idx_valid = 0, el flujo conserva i.
      end
    endcase
  end

endmodule
