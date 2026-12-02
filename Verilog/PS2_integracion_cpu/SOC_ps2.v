`timescale 1ns / 1ps
//============================================================================
// SOC_ps2 : SOC minimo de integracion CPU femtoRV32 + teclado PS/2.
//
// Es una version propia (no modifica el SOC.v de femtoRV/) que demuestra la
// integracion del periferico peripheral_ps2 con la CPU, siguiendo el mismo
// patron del SOC de ejemplo:
//
//   - La CPU (FemtoRV32) y la RAM (bram) se referencian POR NOMBRE; sus
//     fuentes viven en femtoRV/ y se pasan al simulador como archivos de
//     solo lectura (ver README y Makefile de esta carpeta). Aqui no se
//     redefinen ni se copian.
//   - El decodificador usa mem_addr[31:16] para generar el chip-select.
//   - El teclado PS/2 se mapea en el bloque 0x0043_0000 - 0x0043_FFFF.
//   - La RAM responde en 0x0000_xxxx.
//   - Un MUX de lectura devuelve a la CPU la salida del bloque seleccionado.
//
// MAPA DE DIRECCIONES de este SOC de integracion:
//   0x0000_xxxx : RAM (programa + datos)
//   0x0043_xxxx : teclado PS/2  (base PS2_BASE = 0x0043_0000)
//============================================================================
module SOC_ps2 (
    input  clk,       // reloj del sistema
    input  resetn,    // boton de reset (activo en bajo)
    input  clk_ps2,   // linea CLK del conector PS/2
    input  data_ps2   // linea DATA del conector PS/2
);

   wire [31:0] mem_addr;
   reg  [31:0] mem_rdata;
   wire        mem_rstrb;
   wire [31:0] mem_wdata;
   wire [3:0]  mem_wmask;

   // ======================= Chip-Select (decodificador) ===================
   // Se decodifica con mem_addr[31:16]:
   //   cs[0] -> RAM
   //   cs[1] -> teclado PS/2
   // ========================================================================
   reg [1:0] cs;

   // CPU (modulo definido en femtoRV/..../cores/cpu/femtorv32_quark_V2.v).
   FemtoRV32 CPU(
      .clk(clk),
      .reset(resetn),
      .mem_addr(mem_addr),
      .mem_rdata(mem_rdata),
      .mem_rstrb(mem_rstrb),
      .mem_wdata(mem_wdata),
      .mem_wmask(mem_wmask),
      .mem_rbusy(1'b0),
      .mem_wbusy(1'b0)
   );

   wire [31:0] RAM_rdata;
   wire        wr = |mem_wmask;
   wire        rd = mem_rstrb;

   // RAM (modulo definido en femtoRV/..../cores/bram/bram.v).
   bram RAM(
      .clk(clk),
      .mem_addr(mem_addr),
      .mem_rdata(RAM_rdata),
      .mem_rstrb(cs[0] & rd),
      .mem_wdata(mem_wdata),
      .mem_wmask({4{cs[0]}} & mem_wmask)
   );

   // Teclado PS/2 mapeado en memoria.
   wire [31:0] ps2_dout;

   peripheral_ps2 ps2_0 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata[15:0]),
      .cs(cs[1]),
      .addr(mem_addr[4:0]),
      .rd(rd),
      .wr(wr),
      .d_out(ps2_dout),
      .clk_ps2(clk_ps2),
      .data_ps2(data_ps2)
   );

   // ============================ Decodificador ============================
   always @* begin
      case (mem_addr[31:16])       // direcciones -> chip-select
        16'h0043: cs = 2'b10;      // teclado PS/2
        16'h0000: cs = 2'b01;      // RAM
        default:  cs = 2'b01;      // por defecto, RAM
      endcase
   end

   // ============================= MUX de lectura ==========================
   always @* begin
      case (cs)
        2'b10:   mem_rdata = ps2_dout;   // teclado PS/2
        2'b01:   mem_rdata = RAM_rdata;  // RAM
        default: mem_rdata = RAM_rdata;
      endcase
   end

endmodule
