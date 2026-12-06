//============================================================================
// TIMEOUT_PS2 : Control TIMEOUT + datapath (FSM paralela a RX_PS2).
//============================================================================
module TIMEOUT_PS2 #( parameter AV = 2700, parameter PERIODOS = 12 )
( clk , rst , clk_ps2 , comp11 , rx_done , tout );

 input  clk;
 input  rst;
 input  clk_ps2;
 input  comp11;
 input  rx_done;
 output tout;

 wire rst_t, dec_t, comp_tcount;

 controlTIMEOUT_PS2 u_control(
   .clk(clk), .rst(rst), .clk_ps2(clk_ps2), .comp11(comp11),
   .rx_done(rx_done), .comp_tcount(comp_tcount),
   .rst_t(rst_t), .dec_t(dec_t), .tout(tout)
 );

 datapathTIMEOUT_PS2 #(.AV(AV), .PERIODOS(PERIODOS)) u_datapath(
   .clk(clk), .rst(rst), .rst_t(rst_t), .dec_t(dec_t), .comp_tcount(comp_tcount)
 );

endmodule
