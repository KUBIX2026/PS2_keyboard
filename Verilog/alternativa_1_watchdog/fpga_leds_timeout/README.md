# PS/2 → flujo completo → LEDs (mando NES) en Tang Nano 9K

Demo que pasa el byte del teclado por **todo el flujo PS/2** (`PS2_FLUJO`) y
muestra el estado de los botones del mando NES en los seis LEDs de la placa.
El recorrido completo es:

```
RX_PS2 (recepción + watchdog) → ID_trama (identificación) → SALIDA_NES
```

`PS2_FLUJO` entrega `out_RX[7:0]` (un bit por botón) y `leds_ctrl` lo mapea a
los LEDs. El flujo maneja internamente make/break (prefijo `0xF0`), teclas
extendidas (`0xE0`) y el watchdog de timeout del receptor.

## Dependencias

- `PS2_flujo_verilog`: `PS2_FLUJO.v`, `controlPS2_FLUJO.v`, `datapathPS2_FLUJO.v`
  (incluye `SALIDA_NES` inline).
- `Recepcion_verilog`: `RX_PS2.v`, `controlRX_PS2.v`, `datapathRX_PS2.v`
  (recepción con watchdog de timeout).
- `IdentificarTrama_verilog`: `ID_trama.v`.

El watchdog vive en `datapathRX_PS2` (`T_COUNT = 14·AV`): si el teclado deja
de transmitir a mitad de trama, `RX_PS2` aborta y el flujo descarta ese byte
como error, sin alterar los LEDs.

## Archivos de este demo

- `top_ps2_timeout_leds.v` — top de la placa: instancia `PS2_FLUJO` y conecta
  su `out_RX` a `leds_ctrl`. Las líneas PS/2 se conectan directas (el flujo ya
  las sincroniza y filtra internamente).
- `leds_ctrl.v` — mapeo de botones NES a los 6 LEDs.
- `top_ps2_timeout_leds_TB.v` — testbench.
- `tangnano9k.cst` — restricciones de pines.
- `Makefile` — simulación y síntesis.

## Mapeo tecla → LED

Orientación: **LED0 = extremo izquierdo**, **LED5 = extremo derecho**.

| Botón  | índice | scancode make | LED(s) |
|--------|:------:|:-------------:|--------|
| Left   | 6 | `1C` | LED0 |
| Right  | 7 | `23` | LED1 |
| Up     | 4 | `1D` | LED2 |
| Down   | 5 | `1B` | LED3 |
| Start  | 3 | `5A` | LED4 |
| Select | 2 | `29` | LED5 |
| **A**  | 0 | `3B` | **LED0+LED1** (dos de la izquierda) |
| **B**  | 1 | `42` | **LED4+LED5** (dos de la derecha) |

A comparte los dos LEDs de la izquierda con Left y Right; B comparte los dos
de la derecha con Start y Select. Cada LED está encendido solo mientras su
botón esté presionado.

## Simulación

```bash
source digital-logic-design activate
make sim      # compila con iverilog y corre el testbench
make wave     # abre las ondas en gtkwave
```

El testbench comprueba cada botón (make/break), dos botones simultáneos,
paridad inválida (byte descartado) y el caso de **timeout** (teclado detenido
a mitad de trama → el flujo descarta el byte, los LEDs no cambian). El caso de
timeout simula ~1.6 ms, por lo que `make sim` tarda algo más que un demo
normal.

## Síntesis y carga a la FPGA

```bash
source digital-logic-design activate
make synth    # genera top_ps2_timeout_leds.fs (bitstream)
make load     # carga a la SRAM (volátil)
make flash    # graba en la flash (persistente)
```

## Conexión del teclado PS/2

Líneas **open-drain con pull-up a 3.3 V**:

- `PS2_CLK`  → `ps2_clk` (pin 25 en `tangnano9k.cst`).
- `PS2_DATA` → `ps2_dat` (pin 26 en `tangnano9k.cst`).

Reloj (27 MHz, pin 52), reset (pin 4) y LEDs son los estándar del Tang Nano 9K.

## Ajustar el timeout

El valor del watchdog vive en `Recepcion_verilog/datapathRX_PS2.v`
(`localparam AV` y `T_COUNT`). Este demo no lo modifica.
