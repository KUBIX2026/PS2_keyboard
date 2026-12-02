`timescale 1ns / 1ps
//============================================================================
// SOC_ps2_leds : SOC de integracion CPU femtoRV32 + teclado PS/2 + LEDs.
//
// Extiende SOC_ps2.v con un tercer bloque mapeado en memoria: un registro de
// 6 LEDs de SOLO ESCRITURA. Demuestra la cadena COMPLETA en la FPGA:
//
//   teclado PS/2 --(hardware)--> peripheral_ps2 --(bus)--> CPU
//        CPU --(firmware lee botones, calcula patron)--> peripheral_leds --> LEDs
//
// Los LEDs NO estan cableados al teclado: los controla la CPU por software.
// Asi la prueba valida que la CPU realmente lee el periferico y actua.
//
// MAPA DE DIRECCIONES:
//   0x0000_xxxx : RAM (programa + datos)     -> cs[0]
//   0x0043_xxxx : teclado PS/2 (lectura)     -> cs[1]
//   0x0044_xxxx : registro de LEDs (escrit.) -> cs[2]
//
// La CPU (FemtoRV32) y la RAM (bram) se referencian por nombre; sus fuentes
// se pasan al simulador/sintetizador y no se modifican.
//============================================================================
module SOC_ps2_leds (
    input        clk,       // reloj del sistema
    input        resetn,    // reset (activo en bajo)
    input        clk_ps2,   // linea CLK del conector PS/2
    input        data_ps2,  // linea DATA del conector PS/2
    output [5:0] leds       // 6 LEDs (activo en alto)
);

   wire [31:0] mem_addr;
   reg  [31:0] mem_rdata;
   wire        mem_rstrb;
   wire [31:0] mem_wdata;
   wire [3:0]  mem_wmask;

   // Decodificador: cs[0]=RAM, cs[1]=PS/2, cs[2]=LEDs.
   reg [2:0] cs;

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

   bram RAM(
      .clk(clk),
      .mem_addr(mem_addr),
      .mem_rdata(RAM_rdata),
      .mem_rstrb(cs[0] & rd),
      .mem_wdata(mem_wdata),
      .mem_wmask({4{cs[0]}} & mem_wmask)
   );

   // Teclado PS/2 (solo lectura desde la CPU).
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

   // Registro de LEDs (solo escritura desde la CPU).
   wire [31:0] leds_dout;
   peripheral_leds leds_0 (
      .clk(clk),
      .reset(!resetn),
      .d_in(mem_wdata[15:0]),
      .cs(cs[2]),
      .addr(mem_addr[4:0]),
      .rd(rd),
      .wr(wr),
      .d_out(leds_dout),
      .leds(leds)
   );

   // ============================ Decodificador ============================
   always @* begin
      case (mem_addr[31:16])
        16'h0043: cs = 3'b010;   // teclado PS/2
        16'h0044: cs = 3'b100;   // LEDs
        16'h0000: cs = 3'b001;   // RAM
        default:  cs = 3'b001;   // por defecto, RAM
      endcase
   end

   // ============================= MUX de lectura ==========================
   always @* begin
      case (cs)
        3'b010:  mem_rdata = ps2_dout;   // teclado PS/2
        3'b100:  mem_rdata = leds_dout;  // LEDs
        3'b001:  mem_rdata = RAM_rdata;  // RAM
        default: mem_rdata = RAM_rdata;
      endcase
   end

endmodule
