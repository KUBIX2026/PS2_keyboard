//============================================================================
// peripheral_leds : registro de salida de 6 LEDs mapeado en memoria.
//
// Periferico de SOLO ESCRITURA. La CPU escribe un patron de 6 bits en el
// offset 0x00 y el registro lo mantiene en la salida 'leds'. Sigue la misma
// convencion de bus que el resto de perifericos del proyecto.
//
//     clk   : reloj del sistema.
//     reset : reset sincrono activo en alto (en SOC se conecta !resetn).
//     d_in  : bus de escritura de la CPU (se usan d_in[5:0]).
//     cs    : chip-select del periferico (del decodificador del SOC).
//     addr  : mem_addr[4:0], offset del registro.
//     rd    : 1 cuando la CPU hace una lectura.
//     wr    : 1 cuando la CPU hace una escritura.
//     d_out : bus de lectura (devuelve el patron actual, por completitud).
//     leds  : patron de 6 LEDs (activo en alto; el TOP decide la polaridad).
//
// MAPA DE REGISTROS:
//   Offset  Nombre     Acceso      Contenido
//   ------  ---------  ----------  --------------------------------------
//   0x00    LEDS_DATA  Escritura   leds[5:0] <= d_in[5:0]
//                      Lectura     d_out = {26'b0, leds[5:0]}
//============================================================================
module peripheral_leds(
  input         clk,
  input         reset,
  input  [15:0] d_in,
  input         cs,
  input  [4:0]  addr,
  input         rd,
  input         wr,
  output reg [31:0] d_out,

  output reg [5:0] leds
);

  // Decodificador: solo el offset 0x00 selecciona el registro de LEDs.
  wire sel = cs && (addr == 5'h00);

  // --- Escritura del registro de LEDs ---
  always @(posedge clk) begin
    if (reset)
      leds <= 6'b000000;
    else if (sel && wr)
      leds <= d_in[5:0];
  end

  // --- Lectura (devuelve el patron actual) ---
  always @(posedge clk) begin
    if (reset)
      d_out <= 32'b0;
    else if (sel && rd)
      d_out <= {26'b0, leds};
  end

endmodule
