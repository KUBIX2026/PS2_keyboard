//============================================================================
// TIMEOUT_PS2 : watchdog por bit = controlTIMEOUT_PS2 + datapathTIMEOUT_PS2
// (FSM paralela a RX_PS2).  tout = 1 cuando una trama en curso lleva mas de
// AV*PERIODOS ciclos de clk sin un flanco de CLK_PS2.
//============================================================================
module TIMEOUT_PS2 #( parameter AV = 2700, parameter PERIODOS = 1 )
( clk , rst , clk_ps2 , comp11 , tout );

 input  clk;
 input  rst;
 input  clk_ps2;
 input  comp11;     // BIT_COUNT == 11: ninguna trama en curso
 output tout;

 wire rst_t, dec_t, comp_tcount;

 controlTIMEOUT_PS2 u_control(
   .clk(clk), .rst(rst), .clk_ps2(clk_ps2), .comp11(comp11),
   .comp_tcount(comp_tcount),
   .rst_t(rst_t), .dec_t(dec_t), .tout(tout)
 );

 datapathTIMEOUT_PS2 #(.AV(AV), .PERIODOS(PERIODOS)) u_datapath(
   .clk(clk), .rst(rst), .rst_t(rst_t), .dec_t(dec_t), .comp_tcount(comp_tcount)
 );

endmodule
