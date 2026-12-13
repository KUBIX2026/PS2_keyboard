//============================================================================
// PS2_FLUJO : recepcion PS/2 -> identificacion -> registro de botones NES.
//
//   clk        : reloj del sistema.
//   rst        : reset sincrono activo en alto.
//   data_ps2   : linea DATA del teclado.
//   clk_ps2    : linea CLK del teclado.
//   out_RX     : bit 0=A, 1=B, 2=Select, 3=Start, 4=Up, 5=Down,
//                6=Left, 7=Right. 1=presionado, 0=soltado.
//   count_done : IRQ del periferico al RISC-V. Pulso de un ciclo con out_RX estable.
//
//   AV         : ciclos de clk por periodo del reloj PS/2 mas lento
//                (timeout de trama = 12*AV). 27 MHz y 10 kHz -> 2700.
//============================================================================
module PS2_FLUJO #( parameter AV = 2700, parameter REPEAT_CYCLES = AV * 1000 ) (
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

  // Un aviso por cada intervalo REPEAT_CYCLES con teclas activas.
  // Las pulsaciones y sueltas reales tienen prioridad al iniciar un aviso.
  localparam REPEAT_WIDTH = REPEAT_CYCLES > 1 ? $clog2(REPEAT_CYCLES) : 1;
  reg [REPEAT_WIDTH-1:0] repeat_count;
  reg [4:0] repeat_left;
  wire repeat_irq = (repeat_left != 0);
  wire frame_irq;
  wire duplicate_make;

  always @(posedge clk) begin
    if (rst_dp || wr_out || out_RX == 0) begin
      repeat_count <= 0;
      repeat_left <= 0;
    end else begin
      if (repeat_irq) repeat_left <= repeat_left - 1'b1;
      if (repeat_count < REPEAT_CYCLES - 1)
        repeat_count <= repeat_count + 1'b1;
      else if (!repeat_irq && !frame_irq) begin
        repeat_count <= 0;
        repeat_left <= 5'd5;
      end
    end
  end

  // count_done hacia la CPU debe ser UN pulso de 1 ciclo por aviso. Las
  // senales internas frame_irq y repeat_irq duran 30 y 5 ciclos (el
  // control las usa para su temporizado), pero si count_done se expusiera
  // como ese nivel, la CPU re-entraria a la ISR en cada ciclo que la linea
  // siga alta (tras MRET re-acepta la IRQ) -> multiples inputs por un solo
  // aviso. El flanco de subida del nivel interno da exactamente un pulso.
  wire irq_level = frame_irq || repeat_irq;
  reg  irq_level_d;
  always @(posedge clk) begin
    if (rst_dp) irq_level_d <= 1'b0;
    else        irq_level_d <= irq_level;
  end

  assign count_done = irq_level & ~irq_level_d;

  controlPS2_FLUJO u_control(
    .clk(clk), .rst(rst), .rx_done(rx_done), .comp_err(comp_err),
    .is_f0(is_f0), .is_e0(is_e0), .valid_i(valid_i), .comp_done(done_t),
    .rst_dp(rst_dp), .load_rx(load_rx), .set_f0(set_f0), .set_e0(set_e0),
    .duplicate_make(duplicate_make), .repeat_irq(repeat_irq),
    .wr_out(wr_out), .irq(frame_irq), .wait_idle(wait_idle), .idle(idle), .clean(clean)
  );

  datapathPS2_FLUJO #(.AV(AV)) u_datapath(
    .clk(clk), .rst(rst_dp), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .load_rx(load_rx), .set_f0(set_f0), .set_e0(set_e0), .wr_out(wr_out),
    .duplicate_make(duplicate_make), .irq(frame_irq), .wait_idle(wait_idle), .idle(idle), .clean(clean),
    .rx_done(rx_done), .comp_err(comp_err), .is_f0(is_f0), .is_e0(is_e0),
    .valid_i(valid_i), .done_t(done_t), .out_RX(out_RX)
  );

endmodule
