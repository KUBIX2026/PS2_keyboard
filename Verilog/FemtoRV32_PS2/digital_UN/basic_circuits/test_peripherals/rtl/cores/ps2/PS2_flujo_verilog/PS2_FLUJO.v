//============================================================================
// PS2_FLUJO : recepcion PS/2 -> identificacion -> registro de botones NES.
//
//   clk        : reloj del sistema.
//   rst        : reset sincrono activo en alto.
//   data_ps2   : linea DATA del teclado.
//   clk_ps2    : linea CLK del teclado.
//   out_RX     : bit 0=A, 1=B, 2=Select, 3=Start, 4=Up, 5=Down,
//                6=Left, 7=Right. 1=presionado, 0=soltado.
//   count_done : IRQ del periferico al RISC-V. Activa durante 30 ciclos con out_RX estable.
//
//   AV         : ciclos de clk por periodo del reloj PS/2 mas lento
//                (timeout de trama = 12*AV). 27 MHz y 10 kHz -> 2700.
//============================================================================
module PS2_FLUJO #( parameter AV = 2700 ) (
  input        clk,
  input        rst,
  input        data_ps2,
  input        clk_ps2,

  output [7:0] out_RX,
  output       count_done
);

  wire rst_dp;
  wire rx_done;
  wire comp_err;
  wire is_f0;
  wire is_e0;
  wire valid_i;
  wire done_t, wait_idle, idle;
  wire load_rx;
  wire set_f0;
  wire set_e0;
  wire wr_out;
  wire clean;

  controlPS2_FLUJO u_control(
    .clk(clk), .rst(rst), .rx_done(rx_done), .comp_err(comp_err),
    .is_f0(is_f0), .is_e0(is_e0), .valid_i(valid_i), .comp_done(done_t),
    .rst_dp(rst_dp), .load_rx(load_rx), .set_f0(set_f0), .set_e0(set_e0),
    .wr_out(wr_out), .irq(count_done), .wait_idle(wait_idle), .idle(idle), .clean(clean)
  );

  datapathPS2_FLUJO #(.AV(AV)) u_datapath(
    .clk(clk), .rst(rst_dp), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .load_rx(load_rx), .set_f0(set_f0), .set_e0(set_e0), .wr_out(wr_out),
    .irq(count_done), .wait_idle(wait_idle), .idle(idle), .clean(clean),
    .rx_done(rx_done), .comp_err(comp_err), .is_f0(is_f0), .is_e0(is_e0),
    .valid_i(valid_i), .done_t(done_t), .out_RX(out_RX)
  );

endmodule
