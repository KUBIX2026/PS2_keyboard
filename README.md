# Implementación del periférico PS/2

# Función dentro del proyecto
El driver PS/2 desarrollado en este repositorio cumple la función de comunicar la CPU usada en el proyecto KUBIX2026 con teclados regidos bajo el protocolo de comunicación PS/2, de manera que estos dispositivos puedan trabajar como controles siguiendo el mismo formato usado en los demás periféricos que hacen parte del proyecto (control de NES y mouse). Para este fin el driver se encarga de recibir los scancodes de parte del teclado (instrucciones del teclado expresadas en valores de bits), filtrar las teclas que equivalen a cada botón del mando de NES, integrarlos a un flujo general que permita el manejo adecuado de posibles errores e integrar su comunicación con la CPU de manera que esta pueda acceder a los datos recibidos para ser expresados en acciones dentro del juego.


## Índice
- [Para ir al Protocolo PS/2](./Protocolo_PS2.md)

1. [Funciones y arquitectura del periférico](#1-funciones-y-arquitectura-del-periférico)
2. [Diagramas representativos](#2-diagramas-representativos)
3. [Estructura de archivos](#3-estructura-de-archivos)
4. [Descripción de los módulos](#4-descripción-de-los-módulos)
5. [Decisiones de diseño](#5-decisiones-de-diseño)
6. [Variantes alternas del flujo](#6-variantes-alternas-del-flujo)
7. [Créditos](#7-créditos)
8. [Responsables](#8-responsables)

---



## 1. Funciones y arquitectura del periférico

El teclado en todas sus variantes representa cada una de sus teclas como tramas serie de 11 bits; estas son enviadas por las líneas físicas `CLK_PS2` y `DATA_PS2` (<small>explicado más a fondo en [`Protocolo_PS2.md`](./Protocolo_PS2.md)</small>).

Con estos datos el periférico realiza un procesamiento que los vuelve legibles para la CPU y la lógica programable. Para este fin:

1. **Guarda y comprueba**: el driver lee las líneas del bus y las guarda en una trama siguiendo los flancos de bajada del reloj propio del teclado.
2. **Identifica**: recibida la trama, por medio de un *switch-case* se filtran los scancodes equivalentes a un botón del control.
3. **Envía siguiendo un formato establecido**: los datos se exponen en el registro de botones `out_RX[7:0]`; el bit de cada botón queda en `1` al presionar la tecla (*make*) y en `0` al soltarla (*break*, precedido por `F0`).
4. **Detecta errores**: mediante un *timeout* el sistema identifica *glitches* en el envío de las tramas, detiene la recepción a mitad de trama y reinicia para esperar el siguiente envío.
5. **Se integra a la CPU**: ya con el flujo principal en Verilog se exponen sus salidas (`done` y `out_RX`) como señales legibles para la CPU; desde `SOC.v` se instancia el periférico y se le asignan direcciones de memoria, de modo que sean leíbles por las funciones de `hwps2.c`.

A lo largo del documento se explica a fondo cómo cada una de estas partes se realiza mediante el código.

## Mapa de botones
Cada botón tiene su equivalente en tecla para el teclado numérico y el alfanumérico. Tal como se mencionó anteriormente, al presionar una tecla equivalente a un botón se levanta una bandera (índice de bit en `out_RX`) y se baja al soltarse, todo esto según el filtro dado por la identificación de la trama:

<table align="center">
<tr>
<td align="center">
<img src="Imagenes/Controles.svg" alt="Controles de la consola" width="445">
</td>
<td align="center">
<img src="Imagenes/Controles_padNumerico.svg" alt="Controles del pad numérico" width="500">
</td>
</tr>
</table>

<div style="clear: both;"></div>

| Bit | Botón NES | Teclado | Make | Break | Pad | Make | Break |
|:---:|-----------|---------|:----:|:-----:|-----|:----:|:-----:|
| 0 | A      | J       | `3B` | `F0 3B` | 8     | `75`    | `F0 75`    |
| 1 | B      | K       | `42` | `F0 42` | F2    | `06`    | `F0 06`    |
| 2 | Select | Espacio | `29` | `F0 29` | 0     | `70`    | `F0 70`    |
| 3 | Start  | Enter   | `5A` | `F0 5A` | Enter | `E0 5A` | `E0 F0 5A` |
| 4 | Up     | W       | `1D` | `F0 1D` | 2     | `72`    | `F0 72`    |
| 5 | Down   | S       | `1B` | `F0 1B` | 3     | `7A`    | `F0 7A`    |
| 6 | Left   | A       | `1C` | `F0 1C` | .     | `71`    | `F0 71`    |
| 7 | Right  | D       | `23` | `F0 23` | 6     | `74`    | `F0 74`    |



Los scancodes del teclado numérico comparten código con teclas extendidas (por ejemplo `75` es el `8` del teclado numérico y también la flecha ↑ con prefijo `E0`). Por eso `ID_trama` solo acepta esos códigos cuando **no** vienen precedidos por `E0`.

---
## 2. Diagramas representativos
Cada uno de los diagramas aquí desarrollados es la base para el código de Verilog: representan el flujo de datos y los estados en los que se maneja el programa, además de constituir el punto más importante y definitorio para el desarrollo adecuado del driver.
### Diagrama de flujo y FSM de recepción
Tal como se muestra en el diagrama, para la recepción se decidió usar tanto una FSM principal (recepción) como una segunda FSM que maneja el timeout en paralelo a la primera. Cada una de las unidades de control y caminos de datos tiene su equivalente en archivo Verilog y su respectivo top que intercomunica estos archivos.
<p align="center">
  <img src="Imagenes/RX_TECLADO_FINAL.png" alt="Diagrama de caja negra">
</p>

### Diagrama para la identificación de trama
Para este caso, debido a la naturaleza de la identificación, se usó un *switch-case*; igualmente tiene su equivalente en archivo Verilog.
<p align="center">
  <img src="Imagenes/ID_TRAMA_FINAL.png" alt="Diagrama de identificación de trama PS/2" width="300">
</p>

### Diagrama de flujo y FSM del flujo general
De igual manera que la recepción, cuenta con su unidad de control y camino de datos, donde se instancian la recepción e `ID_trama` para conectarlas entre sí. El datapath y la unidad de control se enlazan en su archivo top, de modo que pueda modificar la salida en función de las teclas presionadas.
<p align="center">
  <img src="Imagenes/diagrama_ps2-FLUJO FINAL.png" >
</p>

### Caja negra y diagrama de bloques
Los diagramas de bloques y de caja negra representan el flujo como módulos con entradas y salidas. Esta clase de representación permite realizar adecuadamente la integración, a partir de comprender qué espera y qué entrega nuestro driver.
<p align="center">
<p align="center"><em> Caja negra</em></p>
  <img src="Imagenes/cn_final.png" alt="Diagrama de caja negra del periférico PS/2">
</p>


<p align="center">
<p align="center"><em> Diagrama de bloques</em></p>
  <img src="Imagenes/bloques_final.png" alt="Diagrama de bloques del periférico PS/2">
</p>


---

## 3. Estructura de archivos

### 3.1 Carpetas y archivos del flujo y las pruebas de funcionamiento del driver (`src/integracion/rtl/cores/ps2/`)

| Archivo | Descripción |
| :-- | :-- |
| **`Recepcion_verilog/`** | Archivos propios de la recepción del teclado: la máquina de control de la recepción (`controlRX_PS2.v`), su datapath (`datapathRX_PS2.v`), la máquina de control y el datapath del timeout (`controlTIMEOUT_PS2.v` y `datapathTIMEOUT_PS2.v`) junto con el top de la recepción (`RX_PS2.v`), además de otros archivos de simulación y prueba (testbench y makefile para la carga en la FPGA). |
| **`IdentificarTrama_verilog/`** | Contiene el código encargado de filtrar las tramas (`ID_trama.v`) junto con su makefile y testbench. |
| **`PS2_flujo_verilog/`** | Contiene la máquina de control (`controlPS2_FLUJO.v`), el datapath (`datapathPS2_FLUJO.v`) y el top del driver, junto con archivos de prueba (testbench del envío y del timeout, y el makefile para la carga en la FPGA). |



### 3.2 Archivos de integración (`src/integracion/`)

Conjunto de archivos para la integración con el resto del proyecto KUBIX, basado en el repositorio del curso [`cicamargoba/digital_UN`](https://github.com/cicamargoba/digital_UN).

| Archivo | Descripción |
| :-- | :-- |
| `rtl/cores/ps2/perip_ps2.v` | Envoltorio del periférico: instancia el top del driver, genera la interrupción y expone sus salidas (`buttons` y `done`) permitiendo su lectura por posiciones de memoria. Va acompañado de su makefile y testbench para pruebas. |
| `rtl/SOC.v` | Instancia el periférico y le asigna sus direcciones de memoria, junta las interrupciones de los periféricos y define los pines que usa cada entrada. |
| `firmware/c/libfemtorv/hwps2.c` | Driver en C: mediante funciones en C el programa lee de la lógica programable las salidas del flujo (`hw_ps2_buttons`, los botones presionados, y `hw_ps2_done`). Está pensado para usarse dentro de la lógica de los juegos para consultar el estado de los botones. |
| `firmware/c/libfemtorv/include/peripheral_registers.h` | Mapa de registros (**`PS2_BASE`**, `PS2_BUTTONS`, `PS2_DONE`) |
| `firmware/c/hello.c`, `test_printf.c`, `test_hwmath.c`, `panel_test.c`, `panel_start.S`, `panel_linker.ld`, `include/femtostdlib.h` | Programas de ejemplo y utilidades del SoC base del curso; no forman parte del PS/2 |
| `firmware/firmware_words_src/` | Fuente (`firmware_words.cpp`) y binario del generador de HEX (Linux x86-64) |

---

## 4. Descripción de los módulos

### 4.1 `RX_PS2`: recepción de una trama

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

### 4.2 `ID_trama`: identificación del byte

Bloque **combinacional** (un `case` grande) que implementa la identificación de trama.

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

### 4.3 `PS2_FLUJO`: flujo principal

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
## 6. Variantes alternas del flujo

### 6.1 Watchdog
Ante la posibilidad de que el uso de 2 FSM afectara a la memoria disponible para el driver, se creó una segunda versión del flujo que trabaja con un *watchdog* (una versión del timeout que vive dentro del datapath de la recepción, sin una FSM separada). Sus archivos y variantes de los diagramas se encuentran en `src/alternativa_watchdog`.

### 6.2 Bit a bit
El receptor principal vigila el tiempo de la **trama completa** (`12·AV`) y siempre espera 11 bits. Si un bit llega muy tarde, el error solo se detecta al final y la trama puede quedar desfasada respecto del reloj del teclado. Esta variante cambia la recepción para leer **bit a bit**: si un bit tarda demasiado, corta la trama en ese instante y limpia. Sus archivos están en `src/alternativa_bit_a_bit`.

Qué cambia:

1. **Timeout por bit.** El contador se recarga en cada flanco de `CLK_PS2` y mide el tiempo entre dos flancos (límite `AV`, el doble de la fase más larga legal). Si se agota, la FSM de timeout (4 estados: `ESPERA`, `BAJO`, `ALTO`, `ST_ERROR`) activa `TOUT`, el receptor termina con `error = 1` y limpia el datapath en ese mismo momento.
2. **Bus listo.** El receptor solo se arma cuando `CLK_PS2 = 1` y `DATA_PS2 = 1` llevan estables al menos 4 ciclos (`LISTO`). Un bloque nuevo del datapath cuenta esos ciclos.
3. **Reposo tras un corte.** Después de un timeout el receptor no se rearma hasta que el bus esté en reposo `AV` ciclos (`REPOSO`). Así no toma los bits restantes de la misma trama como una trama nueva. Un error de paridad no exige este reposo largo.

La FSM de control mantiene los mismos 8 estados y la misma codificación; `START` espera el bus listo y `NEG_CLK` y `POS_CLK` pasan a `ST_ERROR` si llega `TOUT`. La interfaz externa del receptor no cambia, así que el flujo, `ID_trama` y el periférico se usan sin modificar.

<p align="center">
  <img src="Imagenes/recepcion_bit_a_bit.png" alt="Diagrama de recepción bit a bit">
</p>

**Limitación conocida:** si el teclado mantiene `CLK` y `DATA` en alto durante `AV` ciclos a mitad de trama, eso es idéntico a un bus en reposo; el resto de la trama se lee como una trama nueva, que casi siempre falla por paridad o formato y el flujo descarta. Un teclado real no hace eso.

Más detalles, tablas de estados y pruebas en [`src/alternativa_bit_a_bit/README.md`](./src/alternativa_bit_a_bit/README.md).

---
## 7. Créditos

- El SoC base, el CPU FemtoRV32 y el material de plantilla provienen del repositorio del curso [`cicamargoba/digital_UN`](https://github.com/cicamargoba/digital_UN), propiedad de [@cicamargo](https://github.com/cicamargoba).
- `ps2.v` es el controlador PS/2 de referencia del proyecto Milkymist (© Takeshi Matsuya, © Sebastien Bourdeauducq, GPL v3). Se incluye como referencia y no forma parte del flujo.
- Protocolo PS/2: referencias técnicas en [`Protocolo_PS2.md`](./Protocolo_PS2.md#créditos-y-referencias).

### Herramientas de código abierto

El diseño se desarrolló, simuló, sintetizó y cargó con herramientas libres:

- **[Icarus Verilog](https://github.com/steveicarus/iverilog)** — simulación de los testbenches.
- **[Yosys](https://github.com/YosysHQ/yosys)** — síntesis lógica.
- **[openFPGALoader](https://github.com/trabucayre/openFPGALoader)** — carga del bitstream a la placa.
- **[GTKWave](https://gtkwave.sourceforge.net/)** — visualización de ondas de simulación.

Placa utilizada para pruebas: **Tang Nano 9K** (Gowin GW1NR-9). Las herramientas de síntesis y carga se distribuyen juntas en la [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build).


## 8. Responsables

| Integrante | Trabajo realizado |
| :--- |:--- |
| Kevin Javier González Luna | Revisión de síntesis adecuada de los diagramas, desarrollo principal de la alternativa principal y asistencia para integracion con la consola, desarrollo conjunto de los diagramas de flujo |
| Iván Felipe Maluche Suárez | Documentación del código,  desarrollo de la alternativa watchdog, desarrollo de los diagramas de bloques y caja negra, desarrollo conjunto de los diagramas de flujo |
| Santiago Guillén | |
