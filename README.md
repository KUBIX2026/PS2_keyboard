# Implementación en Verilog del periférico PS/2

# Función dentro del proyecto
El driver PS/2 desarrollado en este repositorio cumple la función de comunicar la CPU usada en el proyecto KUBIX2026 con teclados regidos bajo el protocolo de comunicación PS/2, de manera que estos dispositivos puedan trabajar como controles siguiendo el mismo formato usado en los demás periféricos que hacen parte del proyecto (control de NES y mouse). Para este fin el driver se encarga de recibir los scancodes de parte del teclado (instrucciones del teclado expresadas en valores de bits), filtrar las teclas que equivalen a cada botón del mando de NES, integrarlos a un flujo general que permita el manejo adecuado de posibles errores e integrar su comunicación con la CPU de manera que esta pueda acceder a los datos recibidos para ser expresados en acciones dentro del juego.


## Índice

1. [Funciones y arquitectura del periférico](#1-funciones-y-arquitectura-del-periférico)
2. [Diagramas representativos](#2-Diagramas-representativos)
2. [Estructura de archivos](#2-estructura-de-archivos)
3. [Descripción de los módulos](#3-descripción-de-los-módulos)
5. [Decisiones de diseño](#5-decisiones-de-diseño)
6. [Dos variantes del flujo: `Verilog/` y SoC](#6-dos-variantes-del-flujo-verilog-y-soc)
7. [Integración en el SoC](#7-integración-en-el-soc)
8. [Verificación](#8-verificación)
9. [Cómo simular y sintetizar](#9-cómo-simular-y-sintetizar)
10. [Trazabilidad diagrama ↔ RTL](#10-trazabilidad-diagrama--rtl)
11. [Créditos](#11-créditos)

---

## 1. Funciones y arquitectura del periférico

El teclado en todas sus variantes representa cada una de sus teclas como tramas serie de 11 bits; estas son enviadas por las líneas físicas `CLK_PS2` y `DATA_PS2` (ver [`/Protocolo_PS2.md`](/Protocolo_PS2.md)). Con estos datos el periférico realiza un procesamiento que los vuelve legibles para la CPU y la lógica programable. Para esto:

1. **Guarda y comprueba**: el driver lee las líneas del bus y las guarda en una trama siguiendo los flancos de bajada (esto sucede en `RX_PS2.v`).
2. **Identifica**: recibida la trama, por medio de un *switch-case* se filtra lo recibido para quedarse solo con los scancodes que representan los botones del control.
3. **Envía siguiendo un formato establecido**: los datos se exponen en el registro de botones `out_RX[7:0]`; el bit de cada botón queda en `1` al presionar la tecla (*make*) y en `0` al soltarla (*break*, precedido por `F0`).
4. **Detecta errores**: mediante un *timeout* el sistema identifica *glitches* en el envío de las tramas, detiene la recepción a mitad de trama y reinicia para esperar el siguiente envío.
5. **Se integra a la CPU**: mediante `perip_ps2.v` se exponen las salidas del flujo (`done` y `out_RX`) como señales legibles para la CPU; desde `SOC.v` se instancia el periférico y se le asignan direcciones de memoria, de modo que sean leíbles por las funciones de `hwps2.c`.

**Mapa de botones:** cada botón tiene su equivalente en tecla para el teclado numérico y el alfanumérico. Cada botón levanta una bandera (índice de bit en `out_RX`) y la baja al soltarse, según `ID_trama.v`:

| Bit | Botón | Teclas (set 2) |
| :-: | :-- | :-- |
| 0 | A | `3B` (J) · `75` (teclado numérico 8) |
| 1 | B | `42` (K) · `06` (F2 del pad) |
| 2 | Select | `29` (Espacio) · `70` (teclado numérico 0) |
| 3 | Start | `5A` (Enter, también Enter del teclado numérico `E0 5A`) |
| 4 | Up | `1D` (W) · `72` (teclado numérico 2) |
| 5 | Down | `1B` (S) · `7A` (teclado numérico 3) |
| 6 | Left | `1C` (A) · `71` (teclado numérico `.`) |
| 7 | Right | `23` (D) · `74` (teclado numérico 6) |
Las teclas del teclado numérico comparten código con teclas extendidas (por ejemplo `75` es el `8` del teclado numérico y también la flecha ↑ con prefijo `E0`). Por eso `ID_trama` solo acepta esos códigos cuando **no** vienen precedidos por `E0`.*
---
## 2-Diagramas-representativos
Cada uno de los diagramas aqui desarrollados son la base para poder desarrollar el codigo de verilog, representan el flujo de datoss y estados en los que se maneja el driver
### Diagramas de flujo y fsm recepcion:
Tal como se muestra en el diagrama para la recepcion se decidio como principal alternativa hacer uso de una segunda FSM que maneje el timeout paralelamente a la recepcion, cada una de las unidades de control y caminos de datos tienen su equivalente en archivo verilog y su respectivo top que intercomunica estos archivos.
<p align="center">
  <img src="Imagenes/RX_TECLADO_FINAL.png" alt="Diagrama de caja negra">
</p>

### Diagramas de identificacion de trama:
Para este caso debido a la naturaleza de la identificacion se hizo uso de un switchcase, igualmente tiene su equivalente en archivo verilog
<p align="center">
  <img src="Imagenes/ID_TRAMA_FINAL.png" alt="Diagrama de identificación de trama PS/2" width="900">
</p>

### Diagrama de flujo y FSM del flujo general:
De igual manera a la recepcion cuenta con su datapath y camino de datos donde instancia la recepcion e ID trama para conectarlas entre si, conectando el datapath y unidad de control en su respectivo top
<p align="center">
  <img src="Imagenes/diagrama_ps2-FLUJO FINAL.png" >
</p>

### Caja negra y Diagrama de bloques
Los diagramas de bloque y caja negra representan el flujo como modulos con entradas y salidas, esto permite realizar adecuadamente la integracion a partir de comprender que espera y que recibe nuestro driver
<p align="center">
  <img src="Imagenes/cn_final.png" 
</p>


---

## 2. Estructura de archivos

### 2.1 Carpetas y archivos del flujo y las pruebas de funcionamiento del driver (`Verilog/integracion_principal/rtl/cores/ps2/`)

| Archivo | Descripción |
| :-- | :-- |
| **`Recepcion_verilog/`** | Archivos propios de la recepción del teclado: la máquina de control de la recepción (`controlRX_PS2.v`), su datapath (`datapathRX_PS2.v`), la máquina de control y el datapath del timeout (`controlTIMEOUT_PS2.v` y `datapathTIMEOUT_PS2.v`) y el top de la recepción (`RX_PS2.v`), además de otros archivos de simulación y prueba (testbench y makefile para la carga en la FPGA). |
| **`IdentificarTrama_verilog/`** | Contiene el código encargado de filtrar las tramas (`ID_trama.v`) junto con su makefile y testbench. |
| **`PS2_flujo_verilog/`** | Contiene la máquina de control (`controlPS2_FLUJO.v`), el datapath (`datapathPS2_FLUJO.v`) y el top del driver, junto con archivos de prueba (testbench del envío y del timeout, y el makefile para la carga en la FPGA). |
| **`perip_ps2.v`** | Envoltorio del periférico: instancia el top del driver, genera la interrupción y expone sus salidas por posiciones de memoria (ver sección 2.2). |


### 2.2 Archivos de integración (`Verilog/integracion_principal`)

Conjunto de archivos para la integración con el resto del proyecto KUBIX, basado en el repositorio del curso [`cicamargoba/digital_UN`](https://github.com/cicamargoba/digital_UN).

| Archivo | Descripción |
| :-- | :-- |
| `rtl/cores/ps2/perip_ps2.v` | Envoltorio del periférico: instancia el top del driver, genera la interrupción y expone sus salidas (`buttons` y `done`) permitiendo su lectura por posiciones de memoria. Va acompañado de su makefile y testbench para pruebas. |
| `rtl/SOC.v` | Instancia el periférico y le asigna sus direcciones de memoria, junta las interrupciones de los periféricos y define los pines que usa cada entrada. |
| `firmware/c/libfemtorv/hwps2.c` | Driver en C: mediante funciones en C el programa lee de la lógica programable las salidas del flujo (`hw_ps2_buttons`, los botones presionados, y `hw_ps2_done`). |
| `firmware/c/libfemtorv/include/peripheral_registers.h` | Mapa de registros (`PS2_BASE`, `PS2_BUTTONS`, `PS2_DONE`) |
| `firmware/c/hello.c`, `test_printf.c`, `test_hwmath.c`, `panel_test.c`, `panel_start.S`, `panel_linker.ld`, `include/femtostdlib.h` | Programas de ejemplo y utilidades del SoC base del curso; no forman parte del PS/2 |
| `firmware/firmware_words_src/` | Fuente (`firmware_words.cpp`) y binario del generador de HEX (Linux x86-64) |

---

## 3. Descripción de los módulos

### 3.1 `RX_PS2`: recepción de una trama

**Interfaz**

| Señal | Dir. | Descripción |
| :-- | :-: | :-- |
| `clk`, `rst` | in | Reloj del sistema (27 MHz) y reset síncrono activo en alto |
| `data_ps2`, `clk_ps2` | in | Líneas del bus, **ya sincronizadas** por el flujo |
| `data_rx[7:0]` | out | Byte recibido, válido mientras `done = 1` |
| `error` | out | `1` si falló la paridad o venció el timeout |
| `done` | out | Pulso de 1 ciclo al terminar una trama (válida, con error o abortada) |

**Camino de datos** (`datapathRX_PS2.v`):

| Bloque | Función |
| :-- | :-- |
| `data_IN` (LSR) | Registro de desplazamiento de 11 bits. Cada bit entra por el MSB y se desplaza hacia el LSB. Al final: `sr[0]` = start, `sr[8:1]` = datos (D0…D7), `sr[9]` = paridad, `sr[10]` = stop |
| `PARITY` (acumulador) | `parity = parity xor DATA` sobre los 8 datos y el bit de paridad (el start y el stop no se acumulan) |
| `COMP_PAR` | `OK_2 = PARITY`: paridad impar correcta |
| `CONTADOR` | `BIT_COUNT`, descendente desde 11, decrementa en cada bit |
| `COMP_BIT` | `OK_1 = (BIT_COUNT == 0)`: ya llegaron los 11 bits |
| `T_CONTADOR` / `COMP_T` | *Watchdog* de trama |

**Máquina de control** (`controlRX_PS2.v`). Entradas: `clk_ps2`, `OK_1`, `OK_2`. Salidas: `RST` (`rst_dp`), `DEC_SH`, `ERROR`.

| Cód. | Estado | `rst_dp` | `dec_sh` | `error` | Transición |
| :-: | :-- | :-: | :-: | :-: | :-- |
| 000 | `START` | 1 | 0 | 0 | → `NEG_CLK` |
| 001 | `NEG_CLK` | 0 | 0 | 0 | `clk_ps2 = 1` → se queda · `clk_ps2 = 0` → `DEC_SH` |
| 010 | `DEC_SH` | 0 | 1 | 0 | → `POS_CLK` |
| 011 | `POS_CLK` | 0 | 0 | 0 | `clk_ps2 = 0` → se queda · `clk_ps2 = 1` → `COMP_BITC` |
| 100 | `COMP_BITC` | 0 | 0 | 0 | `OK_1 = 0` → `NEG_CLK` · `OK_1 = 1` → `COMP_PAR` |
| 101 | `COMP_PAR` | 0 | 0 | — | `OK_2 = 1` → `DONE` · `OK_2 = 0` → `ST_ERROR` (`error = 1`) |
| 110 | `ST_ERROR` | 0 | 0 | 1 | → `DONE` |
| 111 | `DONE` | 0 | 0 | — | → `START` |

El dato se **muestrea en el flanco de bajada** de `CLK_PS2` (estado `DEC_SH`, alcanzado al ver `clk_ps2 = 0`) y la FSM espera el flanco de subida (`POS_CLK`) antes de aceptar el siguiente bit. La captura de `data_rx` se hace en el flanco `COMP_PAR → DONE` (`load = state == COMP_PAR && OK_2`), de modo que el byte esté estable cuando se emite `done`.

**Camino de datos del timeout** (`datapathTIMEOUT_PS2.v`). Es un contador descendente que mide cuánto tarda la recepción de una trama. Parámetros `AV` (ciclos de `clk` por periodo del reloj PS/2) y `PERIODOS`; con `AV = 2700` (10 kHz) y `PERIODOS = 12`, el presupuesto es `T_MAX = 32400` ciclos (≈ 1.2 ms, suficiente para una trama que a 10 kHz dura ≈ 1.05 ms).

| Bloque | Función |
| :-- | :-- |
| `TIMEOUT` (`t_count`) | Contador descendente. Se recarga a `T_MAX` con `rst` o `rst_t`; decrementa mientras `dec_t = 1` y `t_count ≠ 0` |
| `COMP_TCOUNT` | `comp_tcount = (t_count == 0)`: se agotó el presupuesto de la trama |

**Máquina de control del timeout** (`controlTIMEOUT_PS2.v`). Corre en paralelo a la recepción. Entradas: `clk_ps2`, `comp11` (`BIT_COUNT == 11`, línea en reposo entre tramas), `rx_done`, `comp_tcount`. Salidas: `RST_T` (`rst_t`), `DEC_T` (`dec_t`), `TOUT` (`tout`).

| Cód. | Estado | `rst_t` | `dec_t` | `tout` | Transición |
| :-: | :-- | :-: | :-: | :-: | :-- |
| 00 | `START` | 1 | 0 | 0 | → `NEG_CLKPS2` |
| 01 | `NEG_CLKPS2` | 1 | 0 | 0 | `clk_ps2 = 0` → `TIMEOUT` (arranca la cuenta: `rst_t = 0`, `dec_t = 1`) |
| 10 | `TIMEOUT` | — | — | 0 | `rx_done = 1` → `NEG_CLKPS2` (trama a tiempo, recarga) · `comp_tcount = 1` → `ST_ERROR` (`tout = 1`) |
| 11 | `ST_ERROR` | 1 | 0 | 1 | espera la línea en reposo (`comp11 && clk_ps2`) y vuelve a `NEG_CLKPS2` (`tout = 0`) |

Mientras la recepción avanza, cada bit recibido reinicia la cuenta (vía `rx_done`/recarga); si un bit tarda más que el presupuesto, `comp_tcount` se activa, el timeout eleva `tout` (que el receptor trata como `error`) y espera a que la línea quede libre antes de rearmarse, evitando reengancharse a mitad de la siguiente trama.

### 3.2 `ID_trama`: identificación del byte

Bloque **combinacional** (un `case` grande) que implementa el diagrama `id_trama.png`.

| Entrada | Descripción |
| :-- | :-- |
| `data_rx[7:0]` | Byte recibido |
| `E0` | Bandera de prefijo extendido ya acumulada por el flujo |

| Salida | Descripción |
| :-- | :-- |
| `is_f0` | El byte es `F0` (break) |
| `is_e0` | El byte es `E0` (extendido) |
| `indice[2:0]` | Índice del botón (0–7) |
| `idx_valid` | `1` si `indice` es válido (la tecla pertenece al mapa y no está bloqueada por `E0`) |

Los códigos del teclado numérico solo son válidos con `E0 = 0`. El Enter (`5A`) es válido siempre, porque el Enter del teclado numérico (`E0 5A`) debe también dar Start. Cualquier otro byte produce `idx_valid = 0` y el flujo lo ignora.

### 3.3 `PS2_FLUJO`: flujo principal

**Interfaz**: `clk`, `rst`, `data_ps2`, `clk_ps2` → `out_RX[7:0]` (`1` = presionado, `0` = soltado). La variante SoC añade `count_done` (interrupción) y el parámetro `AV`.

**Acondicionamiento de las líneas** (dentro del camino de datos): sincronizador de dos flip-flops para `DATA` y `CLK`, más un **filtro de glitches** para `CLK` que solo cambia su salida tras tres muestras consecutivas iguales.

**Camino de datos** (`datapathPS2_FLUJO.v`):

| Bloque | Función |
| :-- | :-- |
| `RX_TECLADO` + `COMP_ERR` | Instancia `RX_PS2`; guarda el byte y la bandera de error cuando llega `done` |
| `ID_TRAMA` | Instancia `ID_trama` |
| `VALID_i` | Comparador `i ≠ −1` (en el RTL, `i = 4'hF` significa "sin botón") |
| `SALIDA_NES` | Registro `out_RX` y banderas `F0` y `E0`: `out_RX[i] <= ~F0` (presionado en *make*, soltado en *break*) |
| `COUNT_DONE` + `COMP_DONE` | Contador descendente de 30 ciclos; cuando llega a 0, la ventana termina |

**Máquina de control** (`controlPS2_FLUJO.v`):

| Estado | Transición |
| :-- | :-- |
| `START` | → `RX` |
| `RX` | espera `rx_done` → `COMP_ERR` (captura el byte y el error) |
| `COMP_ERR` | `error = 1` → `RX` (descarta la trama) · `error = 0` → `ID_TRAMA` |
| `ID_TRAMA` | si es `F0` o `E0`: guarda el prefijo y vuelve a `RX` · si no → `VALID_i` |
| `VALID_i` | `i` válido → `SALIDA_NES` · no válido → `RX` |
| `SALIDA_NES` | escribe `out_RX[i] = ~F0` → `DONE` |
| `DONE` | ventana de 30 ciclos; al terminar se limpian `F0`, `E0` e `i` |

Los prefijos pertenecen **al siguiente código recibido**: `F0` y `E0` se guardan como banderas, y se borran después de aplicarse. En una tecla extendida soltada (`E0 F0 código`), `E0` sobrevive al `F0`.

---

## 5. Decisiones de diseño

| Decisión | Motivo |
| :-- | :-- |
| **Trama de 11 bits** (start, 8 datos, paridad, stop) | Con 10 bits, el flanco de bajada del bit de stop se tomaría como inicio de la trama siguiente |
| **Desplazamiento a la derecha**, entrada por el MSB | El protocolo envía primero el bit menos significativo; con desplazamiento a la izquierda los bits quedarían invertidos |
| **Sincronizador de 2 FF** para ambas líneas | `CLK_PS2` y `DATA_PS2` son asíncronas respecto a `clk`; evita metaestabilidad |
| **Filtro de 3 muestras en `CLK`** | Rechaza *glitches* cortos que contarían como falsos flancos |
| **FSM que espera niveles** (`CLK = 0`, luego `CLK = 1`) en vez de detectar flancos | Coincide con el diagrama de flujo y simplifica el control; cada bit se cuenta una sola vez |
| **Paridad acumulada sin start ni stop** | El start (`0`) no cambia el XOR, y el stop se excluye para que el resultado sea exactamente la paridad impar de datos + paridad |
| **`F0` y `E0` como banderas** en el flujo | Una tecla puede llegar en 1, 2 o 3 bytes; hay que recordar los prefijos entre tramas |
| **Descartar la trama con error sin tocar `out_RX`** | Un byte corrupto no debe presionar ni soltar un botón |
| ***Watchdog* por trama** (no por bit) | Un solo contador, sin reinicios, cubre una trama completa con margen |
| **Ventana de 30 ciclos** (`count_done`) | Mantiene `out_RX` estable mientras la interrupción está activa, para que el procesador lo lea sin condiciones de carrera |
| **Registro de botones en el periférico** | El procesador solo lee el estado de los 8 botones; no ve prefijos ni bytes crudos |

---

## 6. Variantes del flujo: `Verilog/` y SoC

---

## 7. Integración en el SoC

### 7.1 Registros mapeados en memoria

El envoltorio `peripheral_ps2` (`perip_ps2.v`) se conecta al bus del SoC. Dirección base `PS2_BASE = 0x00480000`:

| Dirección | Nombre | Acceso | Bits | Descripción |
| :-: | :-- | :-: | :-: | :-- |
| `0x00480010` | `PS2_BUTTONS` | R | `[7:0]` | Estado de los botones: `1` = presionado, `0` = soltado |
| `0x00480014` | `PS2_DONE` | R | `[0]` | `count_done`: refleja el pulso de hardware; leerlo **no lo borra** |

Las escrituras se ignoran. La lectura es **registrada**: el dato se captura cuando el periférico está seleccionado (`cs`) y se mantiene sin selección. Una dirección no válida devuelve `0`.

Máscaras y *offsets* en `peripheral_registers.h`: `PS2_BUTTON_A = 1<<0` … `PS2_BUTTON_RIGHT = 1<<7`. *Driver*: `hw_ps2_buttons()` y `hw_ps2_done()` en `hwps2.c`.

### 7.2 Interrupción

`peripheral_ps2` entrega `interrupt_request = count_done`, que se mantiene en alto **30 ciclos** por cada cambio aceptado. En `SOC.v` se combina con la interrupción externa: `cpu_interrupt_request = interrupt_request | ps2_interrupt_request`. Las repeticiones de una tecla mantenida (código *make* repetido) también generan interrupción; el *firmware* las filtra.

### 7.3 Firmware de prueba (`test_ps2.c`)

- Configura el vector de interrupciones (`mtvec`) y habilita interrupciones (`mstatus`).
- La **rutina de servicio (ISR)** lee `hw_ps2_buttons()`, descarta si el estado es igual al anterior y, si cambió, lo encola. La cola circular guarda hasta 15 cambios; si se llena, cuenta los perdidos.
- El **bucle principal** imprime cada estado en hexadecimal por la UART y avisa `OVF` si hubo pérdidas.

### 7.4 Pines y prueba en placa

| Señal | Pin (Tang Nano 9K) |
| :-- | :-: |
| Reloj `clk27` (27 MHz) | 52 |
| Reset `rst_n` (activo en bajo, botón S1) | 4 |
| `ps2_clk` | 25 |
| `ps2_dat` | 26 |
| UART TX | 17 |
| UART RX | 18 |

UART por USB a **57600 baudios, 8N1, sin control de flujo**. Al iniciar, el firmware imprime `PS2 IRQ`. Presionar y soltar el `8` del teclado numérico (botón A) produce `01` y `00`; el Enter del teclado numérico produce `08` y `00`.

Uso de recursos del SoC completo (informe de `nextpnr`, no solo del PS/2): 2 282 de 8 640 LUT4 y 544 flip-flops; el *log* reporta cumplimiento de temporización a 27 MHz.

---

## 8. Verificación

Ejecutadas con Icarus Verilog 12.0.

| Banco de pruebas | Qué comprueba | Resultado |
| :-- | :-- | :-: |
| `RX_PS2_TB` | Trama válida (`5A`) y trama con error de paridad | Casos correctos; **no imprime veredicto automático** |
| `RX_PS2_TIMEOUT_TB` | Trama completa a tiempo sin falso timeout, trama incompleta abortada, recuperación posterior | PASS |
| `ID_trama_TB` | Tabla de códigos, prefijos y bytes desconocidos | **1 caso falla**: espera que `5A` con `E0 = 1` sea inválido, pero el RTL (y el diagrama) lo aceptan como Start; el *testbench* está desactualizado |
| `PS2_FLUJO_TB` | Flujo completo: make/break de botones, prefijo `E0` | PASS (variantes `Verilog/` y SoC) |
| `PS2_FLUJO_TIMEOUT_TB` | Trama incompleta: aborta, `out_RX` no cambia y el flujo se recupera | PASS |
| `top_ps2_timeout_leds_TB` | Demo de LEDs: cada botón, combinaciones, paridad inválida y timeout | PASS |
| `perip_ps2_TB` | Envoltorio: reset, IRQ de 30 ciclos, lectura registrada, dirección inválida, escritura ignorada | PASS |
| `soc_ps2_irq_TB` | SoC completo: arranque del firmware, IRQ, lecturas MMIO y UART `01 00 08 00` | PASS |

**No verificado:** comportamiento con un teclado real en la placa.

---

## 9. Cómo simular y sintetizar

Requisitos: Icarus Verilog 12.0, GNU Make y, para síntesis, OSS CAD Suite (`yosys`, `nextpnr-himbaechel`, `gowin_pack`, `openFPGALoader`). Para recompilar el firmware se necesita el compilador `riscv64-unknown-elf`.

```bash
# Módulos (variante Verilog/)
cd Verilog/Recepcion_verilog        && make sim && make sim_timeout
cd Verilog/IdentificarTrama_verilog && make sim
cd Verilog/PS2_flujo_verilog        && make sim && make sim_timeout
cd Verilog/fpga_leds_timeout        && make sim          # demo LEDs
cd Verilog/fpga_leds_timeout        && make synth && make load   # bitstream y carga a la placa

# SoC completo (variante SoC)
cd Verilog/FemtoRV32_PS2/digital_UN/basic_circuits/test_peripherals/rtl
make -C cores/ps2 sim sim_per WAVES=0   # flujo y envoltorio
make sim_ps2_irq                        # SoC + firmware + UART
make build_tang_nano_9k_ps2             # síntesis, place & route y bitstream
make configure_tang_nano_9k_ps2         # carga a la SRAM de la placa
```

El bitstream ya construido está en `FemtoRV32_PS2/resultados/soc_ps2_tang_nano_9k.fs`.

---

## 10. Trazabilidad diagrama ↔ RTL

| Elemento del diagrama | Implementación |
| :-- | :-- |
| FSM de recepción (RX-3, `recepcion_watchdog.png`) | `controlRX_PS2.v`, estados en `estados.txt` |
| Camino de datos de la recepción: `data_IN`, `PARITY`, `CONTADOR`, `COMP_PAR`, `COMP_BIT`, `T_CONTADOR`, `COMP_T` | `datapathRX_PS2.v` |
| Identificar trama (`id_trama.png`) | `ID_trama.v` |
| Flujo principal (`flujo_ps2.png`): `RX_TECLADO`, `COMP_ERR`, `ID_TRAMA`, `VALID_i`, `SALIDA_NES`, `COMP_DONE` | `datapathPS2_FLUJO.v` |
| Control del flujo (FSM de `flujo_ps2.png`) | `controlPS2_FLUJO.v` |
| Salida hacia el procesador | `perip_ps2.v` (registros e IRQ) y `peripheral_registers.h` (mapa) |

Los diagramas del repositorio (flujo, camino de datos y FSM de cada subsistema) se explican en [`/Readme.md`](/Readme.md).

---

## 11. Créditos

- El SoC base, el CPU FemtoRV32 y el material de plantilla provienen del repositorio del curso [`cicamargoba/digital_UN`](https://github.com/cicamargoba/digital_UN), propiedad de [@cicamargo](https://github.com/cicamargoba).
- `ps2.v` es el controlador PS/2 de referencia del proyecto Milkymist (© Takeshi Matsuya, © Sebastien Bourdeauducq, GPL v3). Se incluye como referencia y no forma parte del flujo.
- Protocolo PS/2: referencias técnicas en [`/Protocolo_PS2.md`](/Protocolo_PS2.md#créditos-y-referencias).


## Responsables

| Integrante |
| :--- |
| Iván Felipe Maluche Suárez |
| Kevin Javier González Luna |
| Santiago Guillén |
