//============================================================================
// leds_timeout_ctrl : visualiza la salida de RX_PS2 (receptor con watchdog).
//
// Latchea con cada pulso 'done' (fin de trama o aborto por timeout):
//   - last_byte  : ultimo byte recibido (data_rx)
//   - last_error : si ese evento fue un error (paridad invalida o timeout)
//
// En los 6 LEDs:
//   - Recepcion correcta : muestra los 6 bits bajos del ultimo byte.
//   - Error (paridad/timeout) : enciende los 6 LEDs (patron 111111) para que
//     el aborto del watchdog sea visible en la placa.
//
// Todo sincrono a clk; el reset limpia el estado mostrado.
//============================================================================
module leds_timeout_ctrl(
  input        clk,
  input        rst,       // reset sincrono activo en alto
  input  [7:0] data_rx,
  input        done,      // pulso: trama completa o aborto por timeout
  input        error,     // valido junto con done: 1 = paridad o timeout
  output [5:0] leds
);

  reg [7:0] last_byte;
  reg       last_error;

  always @(posedge clk) begin
    if (rst) begin
      last_byte  <= 8'h00;
      last_error <= 1'b0;
    end else if (done) begin
      last_byte  <= data_rx;
      last_error <= error;
    end
  end

  // Error -> todos los LEDs encendidos; si no, los 6 bits bajos del byte.
  assign leds = last_error ? 6'b111111 : last_byte[5:0];

endmodule
