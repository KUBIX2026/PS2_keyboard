//============================================================================
// datapathRX_PS2 : Datapath del receptor PS/2
//
// Bloques del diagrama (todos sincronos a clk; dec_sh/rst_dp son pulsos de
// un ciclo generados por el Control):
//   data_IN   : registro de desplazamiento (LSR) de 11 bits
//   PARITY    : acumulador de paridad (XOR)
//   COMP_PAR  : comprueba solo la paridad impar       -> ok_2
//   CONTADOR  : contador descendente BIT_COUNT (11 -> 0) -> dec con dec_sh
//   COMP_BIT  : comparador de bits (BIT_COUNT == 0?)     -> ok_1
//
// Trama PS/2: start + data[8] + paridad + stop (11 bits).
// data_rx = 8 bits de datos (sr[8:1]).
//
// load y done se derivan del estado del Control (no son salidas de ese
// bloque, segun el diagrama): load en COMP_PAR con paridad valida, done en
// el estado DONE.
//
// TIMEOUT (watchdog, alternativa B): corre en paralelo a la recepcion.
// Un contador descendente t_count mide cuanto tarda en avanzar la recepcion.
// Si expira a mitad de trama (antes de 'done'), aborta: reinicia el shift
// register y emite un pulso de error (error=1, data_rx=0, rx_done=1), como
// indica el flujograma. No es una FSM separada: es logica de watchdog dentro
// del datapath.
//============================================================================
module datapathRX_PS2( clk , rst , rst_dp , dec_sh , state , data_ps2 ,
                       data_rx , ok_1 , ok_2 , done , to_error );

 input clk;
 input rst;         // reset global (borra el dato retenido data_hold)
 input rst_dp;
 input dec_sh;
 input [2:0] state; // estado actual del Control, para derivar load y done
 input data_ps2;

 output [7:0] data_rx;
 output ok_1;
 output ok_2;
 output done;
 output to_error;   // 1 (pulso) si expiro el timeout; el error de paridad
                    // lo genera el Control y se combina en RX_PS2.v

 //--------------------------------------------------------------------------
 // Parametros del TIMEOUT.
 //   AV      = f_fpga / f_ps2 : relacion de frecuencias.
 //             f_fpga = 27 MHz (Tang Nano 9K), f_ps2 = 12 kHz (estandar).
 //             AV = 27_000_000 / 12_000 = 2250 (redondeado, sin decimales).
 //   T_COUNT = 14 * AV : presupuesto de ciclos de FPGA para la TRAMA completa.
 //             Una trama son 11 bits (~11*AV); el factor 14 deja ~3 bits de
 //             margen para teclados mas lentos y la latencia de la FSM, de
 //             modo que una trama valida nunca se aborte por error.
 // Para otra frecuencia de reloj o de PS/2, cambie AV (y el factor si varia
 // el peor caso de velocidad del teclado).
 //--------------------------------------------------------------------------
 localparam integer AV      = 2250;        // <-- alterar si cambia el reloj
 localparam integer T_COUNT = 14 * AV;     // = 31500
 localparam integer TW      = 15;          // ancho: 31500 cabe en 15 bits

 // Estados (deben coincidir con controlRX_PS2).
 localparam COMP_PAR = 3'b101;
 localparam DONE     = 3'b111;

 // data_IN : registro de desplazamiento. Al final: sr[0] = start,
 // sr[8:1] = datos, sr[9] = paridad, sr[10] = stop.
 reg [10:0] sr;

 // PARITY : paridad acumulada
 reg parity;

 // CONTADOR : BIT_COUNT descendente, inicia en 11
 reg [3:0] bit_count;

 initial begin
  sr        = 11'd0;
  parity    = 1'b0;
  bit_count = 4'd11;
 end

 //--------------------------------------------------------------------------
 // TIMEOUT : contador descendente del watchdog, medido por TRAMA.
 // El presupuesto T_COUNT = 12*AV cubre la trama completa (11 bits + margen):
 // el contador arranca al entrar la trama (llega el bit de start) y decrementa
 // de corrido cada ciclo de clk, SIN reiniciarse en cada bit. Si llega a 0
 // antes de completar la trama (antes del estado DONE), se aborta.
 // Entre tramas (bit_count == 11) el watchdog se mantiene recargado.
 //--------------------------------------------------------------------------
 reg [TW-1:0] t_count;
 wire rx_activa = (bit_count != 4'd11);           // trama en progreso
 wire timeout   = rx_activa && (t_count == 0);    // se agoto el tiempo de trama

 initial t_count = T_COUNT[TW-1:0];

 always @(posedge clk) begin
   if (rst || rst_dp || !rx_activa || timeout)
     t_count <= T_COUNT[TW-1:0];   // recarga: reset, entre tramas o tras abortar
   else
     t_count <= t_count - 1'b1;    // cuenta durante TODA la trama (no por bit)
 end

 //--------------------------------------------------------------------------
 // data_IN / PARITY / CONTADOR. 'timeout' aborta la trama igual que rst_dp.
 //--------------------------------------------------------------------------
 always @(posedge clk) begin
   if (rst || rst_dp || timeout) begin
     sr        <= 11'd0;
     parity    <= 1'b0;
     bit_count <= 4'd11;
   end else if (dec_sh) begin
     sr        <= {data_ps2, sr[10:1]};   // entra por MSB, desplaza hacia LSB
     bit_count <= bit_count - 1'b1;       // decrementa contador de bits
     if (bit_count != 4'd11 && bit_count != 4'd1)
       parity <= parity ^ data_ps2;       // 8 datos y paridad; start/stop no influyen
   end
 end

 // COMP_BIT : BIT_COUNT == 0?
 assign ok_1 = (bit_count == 4'd0);

 // COMP_PAR : la paridad impar es la unica comprobacion. Los ciclos
 // de inicio y parada ocupan su posicion en la trama de 11 bits.
 assign ok_2 = parity;

 // load : derivado del estado (COMP_PAR con paridad valida). Captura
 // data_rx en el flanco COMP_PAR->DONE, estable y alineado con done.
 wire load = (state == COMP_PAR) & ok_2;

 // Pulso de aborto registrado: se activa UN ciclo despues de 'timeout', de
 // modo que data_rx ya este en 0 cuando se anuncia el done/error del aborto
 // (misma coherencia que el camino normal, donde 'load' precede a 'done').
 reg to_pulse;
 initial to_pulse = 1'b0;
 always @(posedge clk) begin
   if (rst) to_pulse <= 1'b0;
   else     to_pulse <= timeout;
 end

 // done : pulso de fin de recepcion = trama completa (estado DONE) o aborto
 // por timeout. to_error senala solo el aborto por timeout.
 assign done     = (state == DONE) || to_pulse;
 assign to_error = to_pulse;

 // data_RX : registro de SALIDA. Se actualiza con 'load' (dato valido) y se
 // fuerza a 0 en un timeout, como pide el flujograma (data_RX = 0). El
 // borrado ocurre en el flanco de 'timeout'; el done/error del aborto llega
 // un ciclo despues (to_pulse), con data_rx ya estable en 0.
 // Se borra tambien con el reset GLOBAL (no con rst_dp).
 reg [7:0] data_hold;
 initial data_hold = 8'h00;
 always @(posedge clk) begin
   if (rst || timeout) data_hold <= 8'h00;
   else if (load)      data_hold <= sr[8:1];
 end
 assign data_rx = data_hold;

endmodule
