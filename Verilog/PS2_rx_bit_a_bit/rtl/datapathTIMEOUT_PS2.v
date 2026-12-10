//============================================================================
// datapathTIMEOUT_PS2 : bloque TIMEOUT (T_COUNT--) y COMP_TCOUNT (T_COUNT=0?)
//
//   WATCHDOG POR BIT: T_MAX = AV * PERIODOS ciclos de clk entre dos flancos
//   consecutivos de CLK_PS2 (la FSM recarga el contador en cada flanco).
//
//   AV = ciclos de clk por periodo del reloj PS/2 mas lento. Con 27 MHz y
//   10 kHz: AV = 2700. Cada fase (CLK en bajo o en alto) dura como maximo
//   medio periodo (1350 ciclos = 50 us), asi que con PERIODOS = 1 el limite
//   (2700 ciclos = 100 us) es el doble de la fase legal mas larga.
//============================================================================
module datapathTIMEOUT_PS2 #( parameter AV = 2700, parameter PERIODOS = 1 )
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
