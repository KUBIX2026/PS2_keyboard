# PS/2 → LEDs en Tang Nano 9K

El demo instancia `PS2_FLUJO` y muestra su byte `out_RX[7:0]` en los seis
LEDs de la placa. El módulo `top_ps2_leds` conecta el reloj, el reset y las
entradas del teclado al flujo. `leds_ctrl` toma el byte de botones y
`top_ps2_leds` invierte la salida para los LEDs activos en bajo.

## Comportamiento de los LEDs

Un LED permanece encendido mientras esté presionado alguno de los botones
que representa. Si dos botones comparten un LED, este se apaga al soltar
ambos. El prefijo `0xF0` conserva la salida hasta que llega el código
de la tecla que se soltó.

### Mapeo tecla → LED

Orientación: **LED1 = extremo izquierdo**, **LED6 = extremo derecho**.

| Tecla  | índice | scancode make | LED(s) que se encienden |
|--------|:------:|:-------------:|----------------------|
| Left   | 6      | `1C`          | LED1                 |
| Right  | 7      | `23`          | LED2                 |
| Up     | 4      | `1D`          | LED3                 |
| Down   | 5      | `1B`          | LED4                 |
| Start  | 3      | `5A`          | LED5                 |
| Select | 2      | `29`          | LED6                 |
| **A**  | 0      | `3B`          | **LED1+LED2** (dos de la izquierda) |
| **B**  | 1      | `42`          | **LED5+LED6** (dos de la derecha)   |

A comparte los LED1 y LED2 con Left y Right. B comparte los LED5 y LED6 con
Start y Select. El byte `out_RX` conserva un bit independiente por botón.

## Simulación

```bash
source digital-logic-design activate
make sim      # compila con iverilog y corre el testbench
make wave     # abre las ondas en gtkwave
```

El testbench (`top_ps2_leds_TB.v`) envía tramas PS/2 de 11 bits y comprueba
el byte NES y los LEDs al pulsar y soltar cada tecla. También verifica
botones simultáneos, paridad incorrecta y un scancode alternativo.

## Síntesis y carga a la FPGA

Flujo con la OSS CAD Suite (yosys + nextpnr-himbaechel + gowin_pack):

```bash
source digital-logic-design activate
make synth    # genera top_ps2_leds.fs (bitstream)
make load     # carga a la SRAM (volátil) con openFPGALoader
make flash    # graba en la flash (persistente)
```

Después de cargar el diseño, presiona y suelta S1 para iniciar el flujo.

## Conexión del teclado PS/2

El teclado PS/2 usa líneas **open-drain con pull-up a 3.3 V**. Conecta:

- `PS2_CLK`  → pin del header definido en `tangnano9k.cst` (`ps2_clk`, pin 25).
- `PS2_DATA` → pin del header definido en `tangnano9k.cst` (`ps2_dat`, pin 26).
- `GND` y `+5V`/`+3.3V` del teclado según corresponda.

> Ajusta los pines en `tangnano9k.cst` a tu cableado real. Los pines de LEDs,
> reloj (27 MHz, pin 52) y reset (pin 4) son los estándar del Tang Nano 9K.
