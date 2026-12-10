//============================================================================
// RX_PS2 : receptor PS/2 (top) = controlRX_PS2 (FSM) + datapathRX_PS2
//          + TIMEOUT_PS2 (FSM paralela que aborta tramas atascadas)
//
//   data_rx : 8 bits de datos recibidos (validos durante done=1)
//   error   : 1 si fallo la paridad impar O si vencio el timeout (valido con done=1)
//   done    : pulso de 1 ciclo cuando termina una trama (valida, con error o abortada)
//
//   AV      : ciclos de clk por periodo del reloj PS/2 mas lento (T_MAX = 12*AV)
//============================================================================
module RX_PS2( clk , rst , data_ps2 , clk_ps2 , data_rx , error , done );

 parameter AV = 2700;

 input clk;
 input rst;
 input data_ps2;
 input clk_ps2;

 output [7:0] data_rx;
 output error;
 output done;

 wire [7:0] byte_recibido;
 assign data_rx = error ? 8'h00 : byte_recibido;

 wire rst_dp;
 wire dec_sh;
 wire load;
 wire ok_1;
 wire ok_2;
 wire comp11;
 wire tout;

 controlRX_PS2 u_control(
   .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
   .ok_1(ok_1), .ok_2(ok_2), .comp11(comp11), .tout(tout),
   .rst_dp(rst_dp), .dec_sh(dec_sh), .load(load), .error(error), .done(done)
 );

 datapathRX_PS2 u_datapath(
   .clk(clk), .rst(rst), .rst_dp(rst_dp), .dec_sh(dec_sh), .load(load),
   .data_ps2(data_ps2), .data_rx(byte_recibido), .ok_1(ok_1), .ok_2(ok_2), .comp11(comp11)
 );

 // FSM paralela: ve el mismo CLK_PS2 y el mismo done/comp11 que el RX.
 TIMEOUT_PS2 #(.AV(AV)) u_timeout(
   .clk(clk), .rst(rst), .clk_ps2(clk_ps2), .comp11(comp11),
   .rx_done(done), .tout(tout)
 );

endmodule
