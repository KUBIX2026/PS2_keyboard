# Integración del teclado PS/2 con la CPU femtoRV32

Esta carpeta conecta el teclado PS/2 al procesador **femtoRV32** como un
**periférico mapeado en memoria (MMIO)**. La CPU no "ve" el teclado: ve
direcciones de memoria. Leer la dirección `0x0043_0000` devuelve el estado de
los botones. Toda la integración consiste en darle a ese registro una dirección
y conectarlo al bus de la CPU.


---

## Índice

1. [Qué es el periférico](#1-qué-es-el-periférico)
2. [Mapa de memoria](#2-mapa-de-memoria)
3. [Arquitectura y recorrido de un acceso](#3-arquitectura-y-recorrido-de-un-acceso)
4. [Archivos de esta carpeta](#4-archivos-de-esta-carpeta)
5. [Archivos requeridos de `femtoRV/`](#5-archivos-requeridos-de-femtorv)
6. [Toolchain y cómo se genera el firmware](#6-toolchain-y-cómo-se-genera-el-firmware)
7. [Cómo simular](#7-cómo-simular)
8. [Software en C](#8-software-en-c)
9. [Nota sobre `data_ready`](#9-nota-sobre-data_ready)
10. [Prueba en FPGA: CPU → PS/2 → LEDs](#10-prueba-en-fpga-cpu--ps2--leds)
11. [Notas para síntesis](#11-notas-para-síntesis)

---

## 1. Porque solo lecutra en el periférico

El teclado PS/2 es para la CPU un periférico de **solo lectura**. El núcleo
`PS2_FLUJO` (ya existente en el proyecto) recibe las dos líneas físicas del
conector PS/2 — `clk_ps2` y `data_ps2` —, decodifica la trama serie PS/2,
identifica el scancode de la tecla y mantiene un **registro de 8 botones estilo
mando NES** llamado `out_RX`.

La CPU solamente lee el estado cuando quiere.

### Mapa de botones (`out_RX[7:0]`)

| Bit | Tecla  | Máscara C      | Bit | Tecla  | Máscara C       |
|----:|--------|----------------|----:|--------|-----------------|
| 0   | A      | `PS2_BTN_A`      | 4   | Up     | `PS2_BTN_UP`    |
| 1   | B      | `PS2_BTN_B`      | 5   | Down   | `PS2_BTN_DOWN`  |
| 2   | Select | `PS2_BTN_SELECT` | 6   | Left   | `PS2_BTN_LEFT`  |
| 3   | Start  | `PS2_BTN_START`  | 7   | Right  | `PS2_BTN_RIGHT` |

`bit = 1` → tecla presionada; `bit = 0` → tecla soltada. El hardware ya aplica
la semántica de "make" (presionar) y "break" (`0xF0` + scancode = soltar).

---

## 2. Mapa de memoria

El periférico ocupa el bloque **`0x0043_0000` – `0x0043_FFFF`**, seleccionado
cuando `mem_addr[31:16] == 0x0043`. Dentro del bloque, `mem_addr[4:0]` (el
offset) elige el registro. Los registros están alineados a palabra (4 bytes).

| Offset | Nombre        | Acceso  | Contenido devuelto por `d_out`              |
|-------:|---------------|---------|---------------------------------------------|
| `0x00` | `PS2_BUTTONS` | Lectura | `{24'b0, out_RX[7:0]}` — estado de botones  |
| `0x04` | `PS2_STATUS`  | Lectura | `{31'b0, data_ready}` — bit0 = byte nuevo   |

Dirección completa de un registro = `PS2_BASE + offset`:

```
PS2_BUTTONS = 0x0043_0000 + 0x00 = 0x0043_0000
PS2_STATUS  = 0x0043_0000 + 0x04 = 0x0043_0004
```

`data_ready` pasa a 1 cuando el núcleo registra un cambio de estado de teclas y
se **limpia automáticamente** al leer `PS2_STATUS` (leer consume el evento).

Una escritura de la CPU a este bloque no hace nada: el teclado no tiene
registros de escritura.

---

## 3. Arquitectura y recorrido de un acceso

```
         +-----------+   mem_addr / mem_wdata / mem_wmask / mem_rstrb
         | FemtoRV32 |-----------------------------------------------+
         |  (CPU)    |<------------------ mem_rdata -----------------+|
         +-----------+                                               ||
                                                    +----------------v v------+
                                                    | Decodificador (en SOC)  |
                                                    | mem_addr[31:16]:        |
                                                    |   0x0000 -> cs[0] RAM    |
                                                    |   0x0043 -> cs[1] PS/2   |
                                                    +------+-----------+------+
                                                      cs[0]|      cs[1]|
                                                  +--------v-+   +-----v-----------+
                                                  |   bram   |   | peripheral_ps2  |
                                                  |  (RAM)   |   |  decodif. interno|
                                                  +----+-----+   |  + MUX lectura   |
                                                       |         |  + PS2_FLUJO     |
                                                       |         +--+-----------^---+
                                                       |            |  clk_ps2   | data_ps2
                                                       |            v  (pines FPGA)
                                   +-------------------v------------------+
                                   |   MUX de lectura (en SOC):           |
                                   |   mem_rdata = (cs==PS/2) ? ps2_dout   |
                                   |                          : RAM_rdata  |
                                   +--------------------------------------+
```

Recorrido de `lw a1, 0(a0)` con `a0 = 0x0043_0000` (leer los botones):

1. La CPU pone `mem_addr = 0x0043_0000` y activa `mem_rstrb` (lectura).
2. El **decodificador** de `SOC_ps2.v` ve `mem_addr[31:16] == 0x0043` y activa
   `cs[1]` (chip-select del teclado); `cs[0]` (RAM) queda en 0.
3. Dentro de `peripheral_ps2`, el decodificador interno ve `addr == 0x00` y
   selecciona el registro `PS2_BUTTONS`; el MUX de lectura pone
   `d_out = {24'b0, out_RX}`.
4. El **MUX de lectura** del SOC, como `cs` apunta al PS/2, devuelve
   `mem_rdata = ps2_dout`.
5. La CPU recibe el estado de los botones en `a1`.

Una escritura (`sw`) sigue el mismo decodificador; la RAM responde con
`cs[0]` y el teclado ignora las escrituras.

---

## 4. Archivos de esta carpeta

| Archivo | Descripción |
|---|---|
| `perip_ps2.v` | **Envoltorio MMIO** del teclado. Traduce el acceso de bus (`cs`, `addr`, `rd`, `wr`, `d_in`, `d_out`) a los registros del teclado: decodificador interno de offsets + MUX de lectura + instancia de `PS2_FLUJO`. Añade las dos líneas físicas `clk_ps2`/`data_ps2`. |
| `SOC_ps2.v` | **SOC de integración.** Instancia `FemtoRV32` + `bram` + `peripheral_ps2`, implementa el decodificador `mem_addr[31:16]` (`0x0043`=PS/2, `0x0000`=RAM) y el MUX de lectura. Expone `clk_ps2`/`data_ps2` como puertos del SOC. |
| `ps2_core/` | Copia de los **8 fuentes del núcleo PS/2** (ver abajo). No se modifican; son copias de las carpetas `*_verilog` de `../`. |
| `perip_ps2_TB.v` | Testbench a nivel de **bus** (sin CPU): estimula las líneas PS/2 y verifica las lecturas MMIO (`PS2_BUTTONS`, `PS2_STATUS`). |
| `SOC_ps2_TB.v` | Testbench de **integración completa**: usa la CPU real; comprueba que la palabra de RAM que el firmware actualiza refleja lo que la CPU leyó del teclado. |
| `firmware/ps2_test.S` | Firmware de prueba en ensamblador RISC-V (lee botones, guarda en RAM, repite). |
| `firmware/bram.ld` | Linker script del firmware ASM (coloca `start` en `0x0000`, RAM de 8 KB). |
| `ps2_registers.h` | Mapa de registros y máscaras del teclado para el software en C. |
| `hw_ps2.c` | Controlador C del teclado (leer botones, estado, espera). |
| **Prueba en FPGA (CPU → PS/2 → LEDs)** | — |
| `perip_leds.v` | Periférico de salida de 6 LEDs (registro de escritura), base `0x0044`. |
| `SOC_ps2_leds.v` | SOC con RAM + PS/2 + LEDs; expone `leds[5:0]`. |
| `top_ps2_cpu_leds.v` | TOP para Tang Nano 9K (`clk27`, `rst_n`, `ps2_clk`, `ps2_dat`, `led_n`). |
| `tangnano9k.cst` | Restricciones de pines (reloj, reset, LEDs, PS/2). |
| `firmware/ps2_leds.c` | Firmware en C: lee botones, calcula el patrón de LEDs y lo escribe. |
| `firmware/start.S` | Arranque mínimo del firmware en C (pila + `call main`). |
| `firmware/bram_c.ld` | Linker script del firmware en C. |
| `leds_registers.h` | Mapa de registros y máscaras del periférico de LEDs. |
| `SOC_ps2_leds_TB.v` | Testbench de la cadena CPU → PS/2 → LEDs. |
| `Makefile` | Objetivos de simulación, firmware y FPGA. |

Contenido de `ps2_core/` (copias, sin editar):

| Archivo | Origen | Rol |
|---|---|---|
| `PS2_FLUJO.v` | `../PS2_flujo_verilog/` | Top del núcleo: recepción → identificación → registro NES. |
| `controlPS2_FLUJO.v` | `../PS2_flujo_verilog/` | FSM del flujo general. |
| `datapathPS2_FLUJO.v` | `../PS2_flujo_verilog/` | Datapath del flujo general. |
| `RX_PS2.v` | `../Recepcion_verilog/` | Receptor PS/2 (top). |
| `controlRX_PS2.v` | `../Recepcion_verilog/` | FSM del receptor. |
| `datapathRX_PS2.v` | `../Recepcion_verilog/` | Datapath del receptor. |
| `ID_trama.v` | `../IdentificarTrama_verilog/` | Decodifica el scancode → índice de tecla. |
| `salida_nes.v` | `../salida_nes_verilog/` | Registro de botones estilo NES (make/break). |

---

## 5. Archivos utilizado del respositorio digital UN 


La integración necesita **exactamente dos** archivos originados en `femtoRV/`,
que aportan la CPU y la RAM. Se comprobó que ninguno instancia submódulos
externos (`FemtoRV32` y `bram` son autocontenidos), así que no hace falta nada
más.
| Módulo | Archivo (ruta relativa a esta carpeta) | Para qué |
|---|---|---|
| `FemtoRV32` | `../femtorv32_quark_V2.v` | Procesador RV32I que ejecuta el firmware. |
| `bram` | `../bram.v` | RAM de 2048×32 bits; hace `$readmemh("./firmware.hex")` al inicio. |

Estos archivos **no se modifican**: el `Makefile` los pasa directamente a
`iverilog` mediante la variable `FEMTO` (apunta a `..`). Si los mueves de nuevo,
ajusta `FEMTO`.

> `bram.v` lee `./firmware.hex` desde el directorio donde se ejecuta `vvp`
> (esta carpeta). Por eso `make soc` genera `firmware.hex` aquí antes de simular.

---

## 6. Toolchain y cómo se genera el firmware

Se compila con una **toolchain
RISC-V** (gcc + binutils) y se convierte a `firmware.hex` con `objcopy` + `od`:

```
firmware/ps2_test.S
      │  riscv*-gcc -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles -T bram.ld
      ▼
ps2_test.elf
      │  riscv*-objcopy -O binary
      ▼
ps2_test.bin
      │  od -An -tx4 -v | awk  (una palabra de 32 bits por línea, little-endian)
      ▼
firmware.hex     ──►  bram.v lo carga con $readmemh
```

### Toolchain recomendada

Cualquiera de estas sirve; el `Makefile` autodetecta el prefijo (`riscv64-elf-`,
`riscv64-unknown-elf-`, `riscv32-unknown-elf-`, `riscv-none-elf-`,
`riscv64-linux-gnu-`). En esta máquina ya está `riscv64-elf-gcc`.

|
**Recomendación:** la toolchain *bare-metal* `riscv64-unknown-elf-` (newlib) es
la estándar para este tipo de firmware. Genera código RV32I con
`-march=rv32i -mabi=ilp32`. Si tu distro solo trae `riscv64-linux-gnu-`,
también funciona para este firmware mínimo (no usa libc).

Forzar un prefijo concreto:

```bash
make soc CROSS=riscv64-unknown-elf-
```

Si no hay ninguna toolchain, `make firmware` aborta con un mensaje claro.

---

## 7. Cómo simular

Requiere **Icarus Verilog** (`iverilog`, `vvp`) y una toolchain RISC-V (§6).

```bash
make perip      # prueba del periférico a nivel de bus (NO necesita toolchain)
make soc        # integración completa con la CPU (compila el firmware + simula)
make lst        # desensamblado del firmware (depuración)
make wave_soc   # abre SOC_ps2_TB.vcd en GTKWave
make clean      # borra artefactos (.vpp, .vcd, firmware.hex, .elf, .bin)
```

### Resultado esperado de `make soc`

```
firmware.hex generado con riscv64-elf-gcc
OK Reset: sin botones: RAM[16]=00
OK CPU lee A presionado: RAM[16]=01
OK CPU lee A+Start: RAM[16]=09
OK CPU lee solo Start tras soltar A: RAM[16]=08
PASS: integracion CPU femtoRV32 + teclado PS/2
```

El firmware (`firmware/ps2_test.S`) ejecuta en bucle:

```asm
    li   sp, 0x400
    li   a0, 0x00430000       ; a0 = PS2_BASE
loop:
    lw   a1, 0(a0)            ; a1 = MEM[PS2_BUTTONS]  (lectura MMIO del teclado)
    sw   a1, 64(x0)           ; MEM[16] = a1           (guarda en RAM, byte 0x40)
    j    loop
```

El testbench presiona teclas en la línea PS/2 y comprueba que la palabra de RAM
en `0x40` (word 16) refleja el estado leído por la CPU. Eso valida el camino
completo: **CPU → decodificador `0x0043` → periférico → MUX de lectura → CPU**.

El aviso `$readmemh ... Not enough words` es normal: el firmware de prueba es
más pequeño que los 2048 words de la RAM.

---

## 8. Software en C

`ps2_registers.h` define `PS2_BASE`, los offsets (`PS2_BUTTONS`, `PS2_STATUS`)
y las máscaras de botón (`PS2_BTN_*`). `hw_ps2.c` expone:

```c
uint8_t ps2_read_buttons(void);    /* estado de los 8 botones                 */
int     ps2_data_ready(void);      /* 1 si hay byte nuevo (se autolimpia)     */
int     ps2_pressed(uint8_t mask); /* 1 si el botón PS2_BTN_* está presionado  */
uint8_t ps2_wait_buttons(void);    /* espera un cambio y devuelve el estado    */
```

Ejemplo de uso:

```c
#include "ps2_registers.h"
extern int ps2_pressed(uint8_t mask);

if (ps2_pressed(PS2_BTN_START)) { /* ... */ }
```

Para incorporarlo a `libfemtorv`, sigue `AGREGAR_PERIFERICO_A_LIBFEMTORV.md`:
copia `hw_ps2.c` y los prototipos a la librería, añade el `.o` a `OBJECTS` y
recompílala. (Eso es trabajo dentro de `femtoRV/`, fuera del alcance de esta
carpeta.)

---

## 9. Nota sobre `data_ready`

`PS2_FLUJO` sólo expone `out_RX` como puerto; no publica su señal interna
`done`. Por eso `peripheral_ps2` deriva `data_ready` detectando un **cambio**
en `out_RX`. Es suficiente para "hubo una pulsación o liberación nueva". Si se
quisiera un evento por cada byte recibido (incluidos scancodes repetidos),
habría que exponer `done` desde `PS2_FLUJO`, lo que implicaría editar el núcleo;
aquí se mantiene intacto.

---

## 10. Prueba en FPGA: CPU → PS/2 → LEDs

Esta es la versión "probable en placa" del demo original `fpga_leds_verilog`,
pero ahora **la CPU participa**: en lugar de cablear `out_RX` del teclado a los
LEDs por hardware, el **firmware** de la CPU lee los botones del periférico PS/2
y escribe el patrón de LEDs en un **segundo periférico** de salida. Así, lo que
ves en los LEDs demuestra que la CPU realmente lee el teclado y actúa.

### Cadena completa

```
 teclado PS/2 --HW--> peripheral_ps2 (0x0043) --bus--> CPU femtoRV32
       CPU: lee botones, calcula patrón (map_buttons_to_leds) ──┐
                                                                 ▼
                 peripheral_leds (0x0044) <--bus-- CPU escribe el patrón
                       │ leds[5:0]
                       ▼   top_ps2_cpu_leds: led_n = ~leds (activo en bajo)
                   6 LEDs de la placa
```

### Nuevo periférico de LEDs (`peripheral_leds`, base `0x0044`)

| Offset | Nombre      | Acceso     | Contenido                 |
|-------:|-------------|------------|---------------------------|
| `0x00` | `LEDS_DATA` | Escritura  | `leds[5:0] <= d_in[5:0]`  |

El decodificador del `SOC_ps2_leds.v` queda: `0x0000`=RAM, `0x0043`=PS/2,
`0x0044`=LEDs.

### Mapeo tecla → LED (igual que el demo original)

El firmware `firmware/ps2_leds.c` usa exactamente el mapeo de `leds_ctrl.v`.
LED0 = extremo izquierdo … LED5 = extremo derecho.

| LED  | Se enciende con     | LED  | Se enciende con      |
|------|---------------------|------|----------------------|
| LED0 | Left  o A           | LED3 | Down                 |
| LED1 | Right o A           | LED4 | Start  o B           |
| LED2 | Up                  | LED5 | Select o B           |

### Simular la cadena de LEDs

```bash
make sim_leds     # compila ps2_leds.c, simula SOC_ps2_leds_TB
make wave_leds    # formas de onda
```

Salida esperada:

```
firmware.hex (ps2_leds) generado con riscv64-elf-gcc
OK Reset: LEDs apagados: leds=000000
OK Up -> LED2: leds=000100
OK A -> LED0+LED1 (con Up): leds=000111
OK Soltar A -> queda LED2 (Up): leds=000100
OK B -> LED4+LED5 (con Up): leds=110100
PASS: integracion CPU + PS/2 + LEDs
```

### Sintetizar y cargar en el Tang Nano 9K (paso a paso)

El flujo es el mismo que el demo original y usa la **OSS CAD Suite** (yosys +
nextpnr-himbaechel + gowin_pack) más **openFPGALoader** para la carga. El
programa de los LEDs (`firmware/ps2_leds.c`) queda embebido dentro del bitstream:
`make synth` lo compila a `firmware.hex` y `bram.v` lo carga con `$readmemh`, así
que **no hay que programar la memoria por separado**.

**Requisitos (una sola vez):**

- OSS CAD Suite instalada y activada en la terminal. En este proyecto se activa con:

  ```bash
  source digital-logic-design activate
  ```

  Debe dejar en el `PATH`: `yosys`, `nextpnr-himbaechel`, `gowin_pack` y
  `openFPGALoader`. Compruébalo con `command -v yosys openFPGALoader`.
- Toolchain RISC-V (§6) para compilar el firmware.
- En Linux, permisos de USB para la placa (si `openFPGALoader` da error de
  permisos, añade las reglas udev de Sipeed o ejecútalo con `sudo`).

**Conexiones antes de cargar:**

1. Conecta el Tang Nano 9K por USB-C al PC.
2. Cablea el teclado PS/2 a los pines definidos en `tangnano9k.cst`:
   `ps2_clk` → pin 25, `ps2_dat` → pin 26, más `GND` y alimentación del teclado.
   Ajusta esos pines si tu cableado difiere.

**Paso 1 — generar el bitstream:**

```bash
make synth
```

Esto hace, en orden: compila `ps2_leds.c` → `firmware.hex`; `yosys` sintetiza
`top_ps2_cpu_leds`; `nextpnr-himbaechel` hace place & route a 27 MHz con
`tangnano9k.cst`; `gowin_pack` genera **`top_ps2_cpu_leds.fs`** (el bitstream).

**Paso 2 — cargar en la placa. Elige una opción:**

```bash
make load     # carga a la SRAM de la FPGA: rápido, pero se BORRA al apagar
```

o, para que el programa quede grabado de forma permanente:

```bash
make flash    # graba en la flash: persiste tras apagar/reiniciar la placa
```

Usa `make load` para probar/iterar (vuelve a cargarse cada vez que enciendes) y
`make flash` cuando quieras dejarlo fijo en la placa.

**Paso 3 — probar:**

Pulsa el botón de reset **S1** una vez para arrancar la CPU. Luego presiona
teclas en el teclado PS/2; los LEDs reaccionan según el mapeo de §10 (p. ej.
`A` enciende LED0 y LED1; soltar la tecla los apaga). A diferencia del demo
original, el camino pasa por la CPU: teclado → periférico PS/2 → firmware →
periférico de LEDs.

**Recargar tras cambiar el firmware o el RTL:**

```bash
make clean && make synth && make load
```

`make clean` borra el `firmware.hex` y los artefactos; `make synth` los
regenera con tus cambios.

**Si algo no funciona:**

| Síntoma | Posible causa / revisión |
|---|---|
| `make synth` no encuentra `yosys`/`nextpnr`/`gowin_pack` | No activaste la OSS CAD Suite (`source digital-logic-design activate`). |
| `make load`/`make flash` da error de USB | Permisos udev o placa no detectada; prueba `openFPGALoader --detect`. |
| Los LEDs no responden a las teclas | Revisa el cableado y los pines PS/2 en `tangnano9k.cst`; pulsa S1 para resetear; confirma que el teclado recibe alimentación. |
| Tras apagar, el diseño desaparece | Usaste `make load` (SRAM, volátil); usa `make flash` para que persista. |

---

## 11. Notas para síntesis

- La CPU (`FemtoRV32`) y la RAM (`bram`) se sintetizan desde los mismos dos
  archivos de la carpeta padre (§5); no se modifican.
- En simulación el reloj es de 100 MHz; en la placa es el de 27 MHz del
  Tang Nano 9K (lo fija el `.cst` y `nextpnr --freq 27`).
- Si usas otra placa, ajusta `DEVICE`/`FAMILY`/`CST` en el `Makefile` y los
  pines del `.cst`. Las líneas PS/2 son open-drain con pull-up a 3.3 V.
