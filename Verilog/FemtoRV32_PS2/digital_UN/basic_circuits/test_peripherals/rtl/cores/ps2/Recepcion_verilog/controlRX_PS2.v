//============================================================================
// controlRX_PS2 : control del receptor, bit a bit.
//
// Entradas : CLK_PS2, OK_1 (BIT_COUNT = 0), OK_2 (trama valida),
//            LISTO (bus en alto >= T_LISTO), REPOSO (bus en alto >= T_REPOSO),
//            TOUT (watchdog por bit).
// Salidas  : RST_DP, DEC_SH, LOAD, ERROR, DONE.
//
// START es ademas el estado de "bus listo": el datapath se mantiene limpio y
// la FSM solo arma la recepcion (NEG_CLK) cuando CLK y DATA estan los dos en
// alto de forma estable (LISTO). Tras cortar una trama por TOUT se exige el
// reposo largo (REPOSO) para no re-armar a mitad de una trama que el teclado
// sigue enviando (evita el desfase de la trama respecto del reloj). Una trama
// que llega completa (11 flancos) pero invalida (paridad/formato) sigue
// alineada con el reloj y solo exige LISTO.
//
// En NEG_CLK y POS_CLK (espera de cada flanco) un TOUT corta la trama en ese
// instante: ST_ERROR (limpia el datapath) -> DONE (error = 1) -> START.
//============================================================================
module controlRX_PS2( clk , rst , data_ps2 , clk_ps2 , ok_1 , ok_2 , listo , reposo , tout ,
                      rst_dp , dec_sh , load , error , done );

 input clk;
 input rst;
 input data_ps2;
 input clk_ps2;
 input ok_1;
 input ok_2;
 input listo;    // CLK y DATA en alto, estables (>= T_LISTO ciclos)
 input reposo;   // CLK y DATA en alto, estables (>= T_REPOSO ciclos)
 input tout;     // un bit tardo demasiado: abortar la trama en curso

 output reg rst_dp;
 output reg dec_sh;
 output     load;    // pulso COMBINACIONAL: capturar data_rx (trama valida)
 output reg error;
 output reg done;

 parameter START     = 3'b000;
 parameter NEG_CLK   = 3'b001;
 parameter DEC_SH    = 3'b010;
 parameter POS_CLK   = 3'b011;
 parameter COMP_BITC = 3'b100;
 parameter COMP_PAR  = 3'b101;
 parameter ST_ERROR  = 3'b110;
 parameter DONE      = 3'b111;

 reg [2:0] state;
 reg       resync;   // 1 tras un TOUT: exigir REPOSO antes de re-armar

 initial begin
  rst_dp = 0;
  dec_sh = 0;
  error  = 0;
  done   = 0;
  state  = 0;
  resync = 0;
 end

 // load COMBINACIONAL: se activa SOLO en COMP_PAR con trama valida. Asi el
 // datapath captura data_rx en el flanco COMP_PAR->DONE, quedando estable y
 // alineado con el pulso 'done'. Trama invalida (ok_2=0) NO captura.
 assign load = (state == COMP_PAR) & ok_2;

always @(posedge clk) begin
    if (rst) begin
      state  <= START;
      rst_dp <= 0;
      dec_sh <= 0;
      error  <= 0;
      done   <= 0;
      resync <= 0;
    end else begin
    case(state)

      // START: datapath limpio y espera de bus listo (CLK=1 y DATA=1).
      START:begin
        rst_dp <= 1;
        dec_sh <= 0;
        error  <= 0;
        done   <= 0;
        if (resync ? reposo : listo) begin
          resync <= 0;
          state  <= NEG_CLK;
        end else
          state  <= START;
      end

      // NEG_CLK: espera el flanco de bajada. Si ya hay una trama en curso y
      // el CLK no baja a tiempo (TOUT), se aborta de inmediato.
      NEG_CLK: begin
        rst_dp <= 0;
        dec_sh <= 0;
        done   <= 0;
        if (tout) begin
          error  <= 1;
          rst_dp <= 1;          // limpia el datapath en este mismo instante
          resync <= 1;
          state  <= ST_ERROR;
        end else begin
          error <= 0;
          if (clk_ps2)
            state <= NEG_CLK;
          else
            state <= DEC_SH;
        end
      end

      DEC_SH: begin
        rst_dp <= 0;
        dec_sh <= 1;
        error  <= 0;
        done   <= 0;
        state  <= POS_CLK;
      end

      // POS_CLK: espera el flanco de subida, con el mismo corte por TOUT.
      POS_CLK: begin
        rst_dp <= 0;
        dec_sh <= 0;
        done   <= 0;
        if (tout) begin
          error  <= 1;
          rst_dp <= 1;
          resync <= 1;
          state  <= ST_ERROR;
        end else begin
          error <= 0;
          if (clk_ps2)
            state <= COMP_BITC;
          else
            state <= POS_CLK;
        end
      end

      COMP_BITC: begin
        rst_dp <= 0;
        dec_sh <= 0;
        error  <= 0;
        done   <= 0;
        if(ok_1)
          state <= COMP_PAR;
        else
          state <= NEG_CLK;
      end

      COMP_PAR: begin
        rst_dp <= 0;
        dec_sh <= 0;
        done   <= 0;
        // trama valida -> DONE sin error; trama invalida -> ST_ERROR
        // (la captura de data_rx la hace 'load' combinacional con ok_2)
        if(ok_2) begin
          error <= 0;
          state <= DONE;
        end else begin
          error <= 1;     // trama completa pero invalida: sigue alineada, no
          state <= ST_ERROR; // hace falta reposo largo (solo tras un TOUT)
        end
      end

      ST_ERROR: begin
        rst_dp <= 0;
        dec_sh <= 0;
        error  <= 1;       // mantiene el error (paridad/formato o timeout)
        done   <= 0;
        state  <= DONE;
      end

      DONE:begin
        rst_dp <= 0;
        dec_sh <= 0;
        // error ya quedo fijado en COMP_PAR/ST_ERROR; solo se mantiene
        done   <= 1;
        state  <= START;
      end

     default: state <= START;
   endcase
  end
end




`ifdef BENCH
reg [8*40:1] state_name;
always @(*) begin
  case(state)
    START     : state_name = "START";
    NEG_CLK   : state_name = "NEG_CLK";
    DEC_SH    : state_name = "DEC_SH";
    POS_CLK   : state_name = "POS_CLK";
    COMP_BITC : state_name = "COMP_BITC";
    COMP_PAR  : state_name = "COMP_PAR";
    ST_ERROR  : state_name = "ST_ERROR";
    DONE      : state_name = "DONE";
  endcase
end
`endif



endmodule
