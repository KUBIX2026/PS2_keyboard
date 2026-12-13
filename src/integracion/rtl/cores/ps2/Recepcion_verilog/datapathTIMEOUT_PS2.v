//============================================================================
// datapathTIMEOUT_PS2 : bloque TIMEOUT (T_COUNT--) y COMP_TCOUNT (T_COUNT=0?)
//
//   T_MAX = AV * PERIODOS ciclos de clk.  AV = ciclos de clk por periodo del
//   reloj PS/2. Con 27 MHz y el teclado mas lento (10 kHz): AV = 2700, y con
//   12 periodos T_MAX = 32400 (1.2 ms; la trama dura ~1.05 ms a 10 kHz).
//============================================================================
module datapathTIMEOUT_PS2 #( parameter AV = 2700, parameter PERIODOS = 12 )
( clk , rst , rst_t , dec_t , comp_tcount );

 input  clk;
 input  rst;          // reset global
 input  rst_t;        // recarga (de la FSM TIMEOUT)
 input  dec_t;        // decrementa
 output comp_tcount;  // T_COUNT == 0

 localparam T_MAX = AV * PERIODOS;
 localparam W     = $clog2(T_MAX + 1);

 reg [W-1:0] t_count;

 initial t_count = T_MAX;

 always @(posedge clk) begin
   if (rst || rst_t)
     t_count <= T_MAX;
   else if (dec_t && t_count != 0)
     t_count <= t_count - 1'b1;
 end

 assign comp_tcount = (t_count == 0);

endmodule
