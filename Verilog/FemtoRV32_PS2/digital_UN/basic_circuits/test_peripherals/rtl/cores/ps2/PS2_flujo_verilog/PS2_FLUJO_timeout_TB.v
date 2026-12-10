`timescale 1ns / 1ps

//============================================================================
// PS2_FLUJO_timeout_TB : timeout paralelo del RX y resincronizacion.
//
//   AV       : ciclos de clk por periodo PS/2 mas lento (timeout = 12*AV).
//   P_FAST   : periodo rapido (ciclos).
//   GL_CORTO : glitch en CLK de ancho 2 ciclos: lo absorbe el filtro (<3).
//   GL_LARGO : glitch "largo" (ciclos).
//
//   make sim_timeout       -> AV=36   (tiempos comprimidos)
//   make sim_timeout_real  -> AV=2700 (27 MHz y teclado de 10 kHz; ~16.7 kHz rapido)
//============================================================================
module PS2_FLUJO_timeout_TB;

  parameter AV       = 36;
  parameter P_FAST   = 30;
  parameter GL_LARGO = 12;

  reg clk = 0, rst = 1, data_ps2 = 1, clk_ps2 = 1;
  wire [7:0] out_RX;
  wire       count_done;

  PS2_FLUJO #(.AV(AV)) uut(
    .clk(clk), .rst(rst), .data_ps2(data_ps2), .clk_ps2(clk_ps2),
    .out_RX(out_RX), .count_done(count_done)
  );

  parameter PERIOD = 37;
  parameter real DUTY_CYCLE = 0.5;
  parameter OFFSET = 0;
  initial begin
    #OFFSET;
    forever begin
      clk = 0;
      #(PERIOD * (1.0 - DUTY_CYCLE)) clk = 1;
      #(PERIOD * DUTY_CYCLE);
    end
  end

  integer half;                  // ciclos por fase del reloj PS/2
  integer fails = 0, f0 = 0;
  integer ev_err = 0, ev_ok = 0;

  // eventos del receptor (pulso done con/sin error)
  always @(posedge clk) if (uut.rx_done) begin
    if (uut.u_datapath.comp_err) ev_err = ev_err + 1;
    else                         ev_ok  = ev_ok  + 1;
  end

  task bitps2; input b; begin
    data_ps2 = b; repeat (half/2) @(negedge clk);
    clk_ps2  = 0; repeat (half)   @(negedge clk);
    clk_ps2  = 1; repeat (half - half/2) @(negedge clk);
  end endtask

  task byteps2; input [7:0] v; reg [10:0] t; integer k; begin
    t = {1'b1, ~^v, v, 1'b0};
    for (k = 0; k < 11; k = k + 1) bitps2(t[k]);
    data_ps2 = 1; repeat (half) @(negedge clk);
  end endtask

  task idle; input integer n; begin
    data_ps2 = 1; clk_ps2 = 1; repeat (n) @(negedge clk);
  end endtask

  task do_reset; begin
    rst = 1; repeat (4) @(negedge clk); rst = 0; repeat (10) @(negedge clk);
    ev_err = 0; ev_ok = 0;
  end endtask

  task glitch; input integer w; begin
    clk_ps2 = 0; repeat (w) @(negedge clk); clk_ps2 = 1; repeat (3) @(negedge clk);
  end endtask

  task check; input [7:0] exp; input [8*44-1:0] msg; begin
    repeat (60) @(negedge clk);
    if (out_RX !== exp) begin
      fails = fails + 1;
      $display("   FALLA %0s: esperado %02h, obtuvo %02h", msg, exp, out_RX);
    end
  end endtask

  task check_ev; input integer e_err; input [8*30-1:0] msg; begin
    if (ev_err !== e_err) begin
      fails = fails + 1;
      $display("   FALLA %0s: eventos de error = %0d (esperado %0d)", msg, ev_err, e_err);
    end
  end endtask

  // Right (23) y Start (5A) con soltar. 'base' = botones ya activos (fantasmas).
  task secuencia; input [7:0] base; begin
    byteps2(8'h23);                 check(base | 8'h80, "Right pulsa");
    byteps2(8'hF0); byteps2(8'h23); check(base,         "Right suelta");
    byteps2(8'h5A);                 check(base | 8'h08, "Start pulsa");
    byteps2(8'hF0); byteps2(8'h5A); check(base,         "Start suelta");
  end endtask

  // Tras una perturbacion: reposo > timeout, byte desconocido (limpia F0/E0) y secuencia.
  reg [7:0] base;
  task recuperar; begin
    idle(14*AV);
    base = out_RX;
    byteps2(8'h00);
    secuencia(base);
  end endtask

  task inicio; input [8*80-1:0] nombre; begin f0 = fails; $display("%0s", nombre); end endtask
  task fin;    begin if (fails == f0) $display("   -> OK"); end endtask

  integer k, p;
  initial begin
    $display("== AV=%0d  timeout=%0d ciclos (12 periodos) ==", AV, 12*AV);

    inicio("T1  velocidades validas (AV, 1.1*AV, rapida): sin timeouts falsos");
    half = AV/2;        do_reset; secuencia(8'h00); check_ev(0, "T1a");
    half = AV*11/20;    do_reset; secuencia(8'h00); check_ev(0, "T1b");
    half = P_FAST/2;    do_reset; secuencia(8'h00); check_ev(0, "T1c");
    fin;

    inicio("T2  reposo largo sin trama: el timeout no dispara");
    half = AV/2; do_reset; idle(40*AV); check_ev(0, "T2 reposo"); secuencia(8'h00); check_ev(0, "T2");
    fin;

    inicio("T3  limite lento: periodo > 1.14*AV (trama > 12 AV) se aborta y se recupera");
    for (p = 0; p < 5; p = p + 1) begin
      case (p)
        0: half = AV*125/200;
        1: half = AV*13/20;
        2: half = AV*14/20;
        3: half = AV*15/20;
        default: half = AV*17/20;
      endcase
      do_reset; byteps2(8'h23);
      half = AV/2;
      check(8'h00, "T3 trama lenta abortada");
      if (ev_err < 1) begin fails = fails + 1; $display("   FALLA T3: no hubo evento de error"); end
      recuperar;
    end
    fin;

    inicio("T4  reset a mitad de trama (7 de 11 bits tras soltar rst)");
    half = AV/2; rst = 1; repeat (4) @(negedge clk); ev_err = 0; ev_ok = 0;
    begin : trunc
      reg [10:0] t; t = {1'b1, ~^8'h1C, 8'h1C, 1'b0};
      for (k = 0; k < 4; k = k + 1) bitps2(t[k]);
      rst = 0;
      for (k = 4; k < 11; k = k + 1) bitps2(t[k]);
    end
    idle(14*AV);
    check_ev(1, "T4 un solo error por la trama truncada");
    recuperar;
    fin;

    inicio("T5  glitch en CLK en reposo (largo): desfasa 1 bit");
    half = AV/2; do_reset; glitch(GL_LARGO);
    idle(14*AV);
    check_ev(1, "T5 un solo error"); 
    recuperar;
    fin;

    inicio("T6  glitch de 2 ciclos: lo absorbe el filtro (sin evento)");
    half = AV/2; do_reset; glitch(2);
    idle(14*AV);
    check_ev(0, "T6 sin eventos"); secuencia(8'h00); check_ev(0, "T6");
    fin;

    inicio("T7  glitch de 4 ciclos (~110 ns): pasa el filtro y se recupera");
    half = AV/2; do_reset; glitch(4);
    idle(14*AV);
    check_ev(1, "T7 un solo error");
    recuperar;
    fin;

    inicio("T8  glitch en CLK a mitad de trama: se recupera");
    half = AV/2; do_reset;
    begin : mid
      reg [10:0] t; t = {1'b1, ~^8'h1C, 8'h1C, 1'b0};
      for (k = 0; k < 5; k = k + 1) bitps2(t[k]);
      glitch(GL_LARGO);
      for (k = 5; k < 11; k = k + 1) bitps2(t[k]);
    end
    recuperar;
    fin;

    inicio("T9  tras un abort: F0 y E0 quedan limpios (extendido OK)");
    half = AV/2; do_reset; glitch(GL_LARGO); idle(14*AV);
    base = out_RX; byteps2(8'hE0); byteps2(8'h5A); check(base | 8'h08, "T9 E0 5A pulsa Start");
    byteps2(8'hE0); byteps2(8'hF0); byteps2(8'h5A); check(base, "T9 E0 F0 5A suelta");
    fin;

    inicio("T10  reloj atascado: un solo aborto hasta liberar CLK");
    half = AV/2; do_reset;
    clk_ps2 = 0;
    repeat (40*AV) @(negedge clk);
    check_ev(1, "T10 bloqueo");
    idle(AV + 12);  // Reposo filtrado mas sincronizacion y rearme del RX.
    secuencia(8'h00);
    check_ev(1, "T10 recuperacion");
    fin;

    if (fails == 0) $display("PASS: timeout paralelo y resincronizacion (AV=%0d)", AV);
    else            $fatal(1, "FALLAS TOTALES: %0d", fails);
    $finish;
  end

endmodule
