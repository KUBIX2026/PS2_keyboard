//============================================================================
// peripheral_ps2 : envoltorio MMIO del teclado PS/2 para el bus de femtoRV32.
//
// Conecta el nucleo PS2_FLUJO (recepcion + identificacion de trama + registro
// de botones estilo mando NES) al bus de la CPU, siguiendo la misma convencion
// de bus que los perifericos de ejemplo (mult, div, sqrt, bin2bcd):
//
//     clk   : reloj del sistema.
//     reset : reset sincrono activo en alto (en SOC se conecta !resetn).
//     d_in  : bus de escritura de la CPU (no se usa: el teclado es de lectura).
//     cs    : chip-select del periferico (lo genera el decodificador del SOC).
//     addr  : mem_addr[4:0], offset del registro dentro del bloque.
//     rd    : 1 cuando la CPU hace una lectura.
//     wr    : 1 cuando la CPU hace una escritura.
//     d_out : bus de lectura devuelto a la CPU (MUX de lectura).
//
// Lineas fisicas del teclado (salen del SOC a pines de la FPGA):
//     clk_ps2  : linea CLK del conector PS/2.
//     data_ps2 : linea DATA del conector PS/2.
//
// ----------------------------------------------------------------------------
// MAPA DE REGISTROS (todos de SOLO LECTURA; el teclado no recibe operandos)
//
//   Offset  Nombre        Acceso    Contenido
//   ------  ------------  --------  --------------------------------------------
//   0x00    PS2_BUTTONS   Lectura   {24'b0, out_RX[7:0]}
//                                   out_RX[0]=A  [1]=B     [2]=Select [3]=Start
//                                   out_RX[4]=Up [5]=Down  [6]=Left   [7]=Right
//                                   bit=1 => tecla presionada, bit=0 => soltada
//   0x04    PS2_STATUS    Lectura   {31'b0, data_ready}
//                                   data_ready=1 un ciclo cada vez que el nucleo
//                                   termina de procesar un byte PS/2 (pulso done
//                                   de PS2_FLUJO, enganchado hasta que la CPU lee
//                                   este registro).
//
// Una escritura desde la CPU se ignora (no hay registros de escritura).
// El decodificador de direcciones usa los mismos offsets alineados a palabra
// que el resto de perifericos (separacion de 4 bytes).
//============================================================================
module peripheral_ps2(
  input         clk,
  input         reset,
  input  [15:0] d_in,     // no usado: el teclado es de solo lectura
  input         cs,
  input  [4:0]  addr,     // 4/5 LSB de mem_addr
  input         rd,
  input         wr,
  output reg [31:0] d_out,

  // Lineas fisicas del conector PS/2
  input         clk_ps2,
  input         data_ps2
);

  // --------------------------------------------------------------------------
  // Decodificador de direcciones: una linea de 's' por registro de lectura.
  //   s[0] -> PS2_BUTTONS (0x00)
  //   s[1] -> PS2_STATUS  (0x04)
  // --------------------------------------------------------------------------
  reg [1:0] s;

  always @(*) begin
    if (cs) begin
      case (addr)
        5'h00:   s = 2'b01; // PS2_BUTTONS
        5'h04:   s = 2'b10; // PS2_STATUS
        default: s = 2'b00;
      endcase
    end else begin
      s = 2'b00;
    end
  end

  // --------------------------------------------------------------------------
  // Nucleo del teclado. out_RX mantiene el estado de los 8 botones.
  // --------------------------------------------------------------------------
  wire [7:0] out_RX;
  wire       ps2_done;    // pulso de un ciclo al terminar de procesar un byte

  PS2_FLUJO u_ps2(
    .clk(clk),
    .rst(reset),
    .data_ps2(data_ps2),
    .clk_ps2(clk_ps2),
    .out_RX(out_RX)
  );

  // PS2_FLUJO no expone 'done' en su lista de puertos, pero la logica de
  // "dato nuevo" se construye detectando un cambio en out_RX. Para no depender
  // de un puerto ausente, derivamos data_ready a partir del cambio del
  // registro de botones. (Ver README: PS2_FLUJO.out_RX es el unico puerto.)
  reg [7:0] out_RX_prev;
  assign ps2_done = (out_RX != out_RX_prev);

  // --------------------------------------------------------------------------
  // Bit de estado "data_ready": se pone a 1 cuando cambia el registro de
  // botones y se limpia cuando la CPU lee PS2_STATUS (offset 0x04).
  // --------------------------------------------------------------------------
  reg data_ready;

  always @(posedge clk) begin
    if (reset) begin
      out_RX_prev <= 8'h00;
      data_ready  <= 1'b0;
    end else begin
      out_RX_prev <= out_RX;
      if (ps2_done)
        data_ready <= 1'b1;               // llego/cambio un byte
      else if (cs && rd && (addr == 5'h04))
        data_ready <= 1'b0;               // la CPU leyo el estado -> se limpia
    end
  end

  // --------------------------------------------------------------------------
  // MUX de lectura: devuelve por d_out el registro seleccionado.
  // --------------------------------------------------------------------------
  always @(posedge clk) begin
    if (reset)
      d_out <= 32'b0;
    else if (cs) begin
      case (s)
        2'b01:   d_out <= {24'b0, out_RX};      // PS2_BUTTONS
        2'b10:   d_out <= {31'b0, data_ready};  // PS2_STATUS
        default: d_out <= 32'b0;
      endcase
    end
  end

endmodule
