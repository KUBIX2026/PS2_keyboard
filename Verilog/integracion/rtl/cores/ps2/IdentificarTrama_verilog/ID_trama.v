module ID_trama(
  input  [7:0] data_rx,   // byte recibido del RX_PS2
  input        E0,        // bandera: el byte anterior fue el prefijo 0xE0

  output reg       is_f0,
  output reg       is_e0,
  output reg [2:0] indice,
  output reg       valid_i
);

  always @(*) begin
    is_f0   = 1'b0;
    is_e0   = 1'b0;
    indice  = 3'd0;     // sin significado mientras valid_i = 0
    valid_i = 1'b0;

    case (data_rx)
      8'hF0: is_f0 = 1;
      8'hE0: is_e0 = 1;
      8'h5A: begin indice = 3; valid_i = 1; end // Enter y Enter del pad
      default: if (!E0) begin
        case (data_rx)
          8'h3B, 8'h75: begin indice = 3'd0; valid_i = 1; end
          8'h42, 8'h06: begin indice = 3'd1; valid_i = 1; end
          8'h29, 8'h70: begin indice = 3'd2; valid_i = 1; end
          8'h1D, 8'h72: begin indice = 3'd4; valid_i = 1; end
          8'h1B, 8'h7A: begin indice = 3'd5; valid_i = 1; end
          8'h1C, 8'h71: begin indice = 3'd6; valid_i = 1; end
          8'h23, 8'h74: begin indice = 3'd7; valid_i = 1; end
          default: ;
        endcase
      end
    endcase
  end
endmodule
