//============================================================================
// PS2_FLUJO (integracion_watchdog) : recepcion PS/2 -> identificacion ->
// registro de botones NES. Usa el receptor con watchdog de timeout INLINE
// (Recepcion_verilog) y SALIDA_NES inline en el datapath del flujo.
//
// Incluye el estado WAIT_IDLE (flujo_idle.png): tras un error de recepcion la
// FSM espera a que la linea lleve ~100us en reposo antes de reintentar, para
// no reenganchar a mitad de la siguiente trama (anti-corrimiento).
//
//   clk        : reloj del sistema.
//   rst        : reset sincrono activo en alto (reset GLOBAL del periferico).
//   data_ps2   : linea DATA del teclado.
//   clk_ps2    : linea CLK del teclado.
//   out_RX     : bit 0=A, 1=B, 2=Select, 3=Start, 4=Up, 5=Down,
//                6=Left, 7=Right. 1=presionado, 0=soltado.
//   count_done : "done" del sistema expuesto al periferico/IRQ. Es la senal
//                rx_complete del flujo (salida de COMP_DONE): vale 1 mientras
//                la recepcion esta completa y out_RX estable. Se expone con el
//                nombre 'count_done' para encajar con perip_ps2.v sin tocarlo.
//============================================================================
module PS2_FLUJO(
  input        clk,
  input        rst,
  input        data_ps2,
  input        clk_ps2,

  output [7:0] out_RX,
  output       count_done   // = rx_complete (done del sistema) visible al periferico
);

  wire rst_dp;
  wire rx_done;
  wire comp_err;
  wire is_f0;
  wire is_e0;
  wire idx_valid;
  wire valid_i;
  wire rx_complete;          // "done" del sistema (salida de COMP_DONE)
  wire idle;                 // WAIT_IDLE: linea en reposo ~100us
  wire load_rx;
  wire load_i;
  wire salida_start;
  wire count_done_pulse;     // senal interna del control hacia el contador DONE
  wire clear_done;

  controlPS2_FLUJO u_control(
    .clk(clk), .rst(rst), .rx_done(rx_done), .comp_err(comp_err),
    .is_f0(is_f0), .is_e0(is_e0), .idx_valid(idx_valid), .valid_i(valid_i),
    .rx_complete(rx_complete), .idle(idle),
    .rst_dp(rst_dp), .load_rx(load_rx), .load_i(load_i),
    .salida_start(salida_start), .count_done(count_done_pulse), .clear_done(clear_done)
  );

  // rst_dp reinicia la recepcion (START/WAIT_IDLE); rst_sys = reset global del
  // periferico, borra out_RX, F0/E0 y el contador idle.
  datapathPS2_FLUJO u_datapath(
    .clk(clk), .rst(rst_dp), .rst_sys(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .load_rx(load_rx), .load_i(load_i), .salida_start(salida_start),
    .count_done(count_done_pulse), .clear_done(clear_done),
    .rx_done(rx_done), .comp_err(comp_err), .is_f0(is_f0), .is_e0(is_e0),
    .idx_valid(idx_valid),
    .valid_i(valid_i), .rx_complete(rx_complete), .idle(idle), .out_RX(out_RX)
  );

  // Expone el "done" del sistema (rx_complete) como puerto count_done.
  assign count_done = rx_complete;

endmodule
