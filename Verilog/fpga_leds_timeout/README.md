# PS/2 → RX_PS2 (watchdog de timeout) → LEDs en Tang Nano 9K

Demo para probar el receptor PS/2 con **watchdog de timeout** de la carpeta
`Recepcion_verilog`. Instancia directamente `RX_PS2` (sin `PS2_FLUJO` ni
ningún otro módulo externo) y muestra su resultado en los seis LEDs de la
placa.

## Dependencias

Solo `Recepcion_verilog`:

- `RX_PS2.v`, `controlRX_PS2.v`, `datapathRX_PS2.v`

El `datapathRX_PS2` incluye el watchdog: un contador descendente (`T_COUNT =
12·AV`, con `AV = f_fpga/f_ps2 = 27 MHz / 12 kHz = 2250`) que aborta la trama
si el teclado deja de transmitir a mitad de recepción.

## Archivos de este demo

- `top_ps2_timeout_leds.v` — top de la placa. Sincroniza y filtra las líneas
  PS/2 al reloj de 27 MHz y conecta `RX_PS2` con el visualizador de LEDs.
- `leds_timeout_ctrl.v` — latchea con cada `done` el último byte y su estado
  de error, y maneja los LEDs.
- `top_ps2_timeout_leds_TB.v` — testbench.
- `tangnano9k.cst` — restricciones de pines.
- `Makefile` — simulación y síntesis.

## Qué muestran los LEDs

`leds_timeout_ctrl` guarda el resultado de cada evento `done` de `RX_PS2`:

- **Recepción correcta** → los 6 LEDs muestran los 6 bits bajos del byte
  recibido (`data_rx[5:0]`).
- **Error** (paridad inválida **o** timeout) → los 6 LEDs se encienden
  (`111111`), de modo que el aborto del watchdog es visible en la placa.

## Simulación

```bash
source digital-logic-design activate
make sim      # compila con iverilog y corre el testbench
make wave     # abre las ondas en gtkwave
```

El testbench comprueba:

1. Byte correcto `0x5A` → LEDs `011010`.
2. Paridad inválida → LEDs `111111`.
3. **Timeout**: envía medio frame, detiene el teclado y espera a que expire el
   watchdog (`T_COUNT = 27000` ciclos ≈ 972 µs con el reloj del TB) → LEDs
   `111111`; luego una trama válida vuelve a mostrar el byte.

> El caso de timeout simula ~1 ms, por lo que `make sim` tarda algo más que
> un demo normal.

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

Ajusta los pines a tu cableado real. Reloj (27 MHz, pin 52), reset (pin 4) y
LEDs son los estándar del Tang Nano 9K.

## Ajustar el timeout

El valor del watchdog vive en `Recepcion_verilog/datapathRX_PS2.v`
(`localparam AV` y `T_COUNT`). Para otro reloj de FPGA o de PS/2, cambia `AV`
allí. Este demo no lo modifica.
