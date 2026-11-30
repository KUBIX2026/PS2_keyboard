# Diagramas de flujo del driver PS/2

## Índice

- [Flujo principal](#flujo-principal)
- [Recepción del teclado](#recepción-del-teclado)
- [Transmisión al teclado](#transmisión-al-teclado)
- [Identificación de trama](#identificación-de-trama)
- [Diagrama caja negra](#diagrama-caja-negra)
- [Diagrama bloques](#diagrama-bloques)
- [Documentación del proyecto](Ps2_alProyecto.md)
- [Protocolo PS/2](Protocolo_PS2.md)


## Diagrama caja negra 

<p align="center">
  <img src="Imagenes/A%20-%20cn.svg" alt="Diagrama de caja negra">
</p>

## Flujo principal

<p align="center">
  <img src="diagramas/PS2%20flujo.drawio.svg" alt="Flujo principal">
</p>

## Recepción del teclado

<p align="center">
  <img src="diagramas/ps2-Recepcion.svg" alt="Recepción del teclado">
</p>

## Transmisión al teclado

<p align="center">
  <img src="diagramas/Transmision%20teclado.svg" alt="Transmisión al teclado">
</p>

## Identificación de trama

<p align="center">
  <img src="diagramas/Identificar%20trama.svg" alt="Identificación de trama">
</p>


## Diagrama bloques

<p align="center">
  <img src="Imagenes/Diagrama-de-bloques_v3.svg" alt="Diagrama de bloques">
</p>

### 5.1 Diagrama de flujo (FP-1)
 
<p align="center">
  <img src="Imagenes/1_diagrama_de_flujo.svg" alt="Diagrama de flujo principal del driver PS/2" width="420">
  <br><em>Figura FP-1. Diagrama de flujo principal.</em>
</p>
Descripción del algoritmo
 
1. **Inicio:** `out_RX[0:7] = 0`, `F0 = 0`, `done_t = 0`, `Error = 0`.
2. **`RX_Teclado`:** subproceso de recepción de una trama del teclado (sección 6).
3. **¿`Error = 1`?** Si la trama es inválida se descarta y se vuelve a recibir.
4. **`Identificar trama`:** interpreta el byte recibido y actualiza `F0` e `i`.
5. **¿`i = -1`?** Si la trama no tiene botón asociado, se limpian las banderas.
6. En caso contrario, **`out_RX[i] = ~F0`**: el bit `i` queda en 1 al presionar la tecla y en 0 al soltarla (`F0 = 1`).
7. **Espera `done_t = 30`:** el contador `done_t` se incrementa hasta 30 antes de limpiar. <!-- TODO (autor): indicar en una frase el motivo del valor 30 (p. ej. tiempo de mantenimiento de la salida, ciclos de CLK_SYS). -->
8. **Limpieza:** `F0 = 0`, `done_t = 0`, `i = -1` y retorno a la recepción.
### 5.2 Camino de datos (FP-2)
 
<p align="center">
  <img src="Imagenes/2_data_path (1).svg" alt="Camino de datos del flujo principal" width="700">
  <br><em>Figura FP-2. Camino de datos del flujo principal.</em>
</p>
| Bloque | Función | Entradas | Salidas |
| :-- | :-- | :-- | :-- |
| `RX_TECLADO` | Recibe una trama PS/2 (ver sección 6) | `DATA_PS2`, `CLK_PS2`, `RST` | `data_RX[0:7]`, `ERROR` |
| `COMP_ERR` | Comparador: ¿`ERROR = 1`? | `ERROR`, `RST` | `COMP_ERR` |
| `ID_TRAMA` | Identifica la trama recibida | `data_RX[0:7]` | `F0`, `i` |
| `VALID_i` | Comparador: ¿`i = -1`? | `i` | `VALID_i` |
| `SALIDA_NES` | Escribe `out_RX[i] = ~F0` y retiene el resto de bits | `i`, `F0`, `out_RX` (realimentada), `RST` | `out_RX[0:7]` |
| `COMP_DONE` | Contador y comparador: ¿`done_t = 30`? | `done_t` (realimentada), `RST` | `DONE`, `done_t` |
 
### 5.3 Máquina de estados (FP-3)
 
<p align="center">
  <img src="Imagenes/3_fsm (1).svg" alt="Máquina de estados del flujo principal" width="700">
  <br><em>Figura FP-3. Máquina de control del flujo principal.</em>
</p>
La unidad de control recibe `VALID_i`, `COMP_ERR`, `DONE` (más `CLK_SYS`, `DATA_PS2` y `CLK_PS2`) y emite `RST`.
 
| Estado | `rst` | Transición |
| :-- | :-: | :-- |
| `START` | 1 | Incondicional → `RX` |
| `RX` | 0 | → `COMP_ERR` |
| `COMP_ERR` | 0 | `COMP_ERR = 1` → `RX` · `COMP_ERR = 0` → `ID_TRAMA` |
| `ID_TRAMA` | 0 | → `VALID_i` |
| `VALID_i` | 0 | `i = -1` → `clean` · `i >= 0` → `SALIDA_NES` |
| `SALIDA_NES` | 0 | → `DONE` |
| `DONE` | 0 | `done_t < 30` → `DONE` · `done_t >= 30` → `clean` |
| `clean` | 0 | → `RX` |
 
---
 
## 6. Recepción teclado → host
 
Implementa la capa de protocolo: el teclado genera el reloj y el host debe **muestrear `DATA_PS2` mientras `CLK_PS2` está en bajo**, tomando los bits de la trama en orden (start, 8 bits de datos con el menos significativo primero, paridad impar y stop). Ver el detalle del protocolo en [`Protocolo_PS2.md`](Protocolo_PS2.md).
 
### 6.1 Diagrama de flujo (RX-1)
 
<p align="center">
  <img src="Imagenes/recepcion_1_diagrama_de_flujo.svg" alt="Diagrama de flujo de la recepción teclado a host" width="380">
  <br><em>Figura RX-1. Diagrama de flujo de la recepción teclado → host.</em>
</p>
**Descripción del algoritmo**
 
1. **Inicio:** `bit_count` se carga con el número de bits de la trama, `parity = 0`, `data_IN = 0`, `done = 0`.
2. **¿`CLK_PS2 = 0`?** Espera el flanco de bajada del reloj del teclado.
3. **Captura:** `data_IN[0] = DATA`, `parity = parity xor DATA`, `data << 1`, `bit = bit - 1`.
4. **¿`CLK_PS2 = 1`?** Espera a que el reloj vuelva a alto antes de aceptar el siguiente bit.
5. **¿`bit_count = 0`?** Si faltan bits, se vuelve al paso 2.
6. **¿`parity = 1`?** (paridad impar correcta). Si se cumple, `data_RX = data_IN[1:8]` y la recepción termina en `Done`; si no, `Error = 1` y `data_RX = 0`.
### 6.2 Camino de datos (RX-2)
 
<p align="center">
  <img src="Imagenes/recepcion_2_data_path.svg" alt="Camino de datos de la recepción" width="650">
  <br><em>Figura RX-2. Camino de datos de la recepción.</em>
</p>
| Bloque | Tipo | Función | Control / entradas | Salida |
| :-- | :-- | :-- | :-- | :-- |
| `data_IN` | Registro de desplazamiento (LSR) | Almacena los bits recibidos | `RST`, `DEC_SH`, `DATA_PS2` | `data_RX[0:7]` |
| `PARITY` | Acumulador | `parity = parity xor DATA` | `RST`, `DEC_SH`, `DATA_PS2` | paridad acumulada |
| `COMP_PAR` | Comparador | ¿`PARITY = 1`? (paridad impar) | `PARITY` | `OK_2` |
| `CONTADOR` | Contador descendente | `BIT_COUNT` se decrementa por bit | `RST`, `DEC_SH` | `BIT_COUNT` |
| `COMP_BIT` | Comparador | ¿`BIT_COUNT = 0`? | `BIT_COUNT` | `OK_1` |
 
### 6.3 Máquina de estados (RX-3)
 
<p align="center">
  <img src="Imagenes/recepcion_3_fsm.svg" alt="Máquina de estados de la recepción" width="760">
  <br><em>Figura RX-3. Unidad de control de la recepción (Control RX).</em>
</p>
Entradas del control: `DATA_PS2`, `CLK_PS2`, `OK_1`, `OK_2`. Salidas: `RST`, `DEC_SH`, `ERROR`.
 
| Estado | `rst` | `dec_sh` | `error` | Transición |
| :-- | :-: | :-: | :-: | :-- |
| `START` | 1 | 0 | 0 | Incondicional → `NEG_CLK` |
| `NEG_CLK` | 0 | 0 | 0 | `CLK_PS2 = 1` → permanece · `CLK_PS2 = 0` → `DEC_SH` |
| `DEC_SH` | 0 | 1 | 0 | → `POS_CLK` |
| `POS_CLK` | 0 | 0 | 0 | `CLK_PS2 = 0` → permanece · `CLK_PS2 = 1` → `COMP_BITC` |
| `COMP_BITC` | 0 | 0 | 0 | `OK_1 = 0` → `NEG_CLK` · `OK_1 = 1` → `COMP_PAR` |
| `COMP_PAR` | 0 | 0 | 0 | `OK_2 = 1` → `Done` · `OK_2 = 0` → estado de error |
| Error | 0 | 0 | 1 | → fin de recepción con `ERROR = 1` |
| `Done` | — | — | 0 | Trama válida: `data_RX` disponible |
 
---
 
## 7. Transmisión host → teclado e identificación de trama (en elaboración)
 
Estos diagramas aún no tienen versión final. Se mantienen aquí las versiones de trabajo.
 
<p align="center">
  <img src="diagramas/Transmision%20teclado.svg" alt="Transmisión host a teclado (versión de trabajo)" width="500">
  <br><em>Figura TX. Transmisión host → teclado (versión de trabajo).</em>
</p>
<p align="center">
  <img src="diagramas/Identificar%20trama.svg" alt="Identificación de trama (versión de trabajo)" width="500">
  <br><em>Figura ID. Identificación de trama (versión de trabajo).</em>
</p>
---
 
## 8. Trazabilidad diagrama ↔ RTL
 
La implementación de la recepción está en [`Verilog/Recepcion_verilog/`](Verilog/Recepcion_verilog/).
 
| Elemento de diseño | Archivo Verilog |
| :-- | :-- |
| Control RX (FSM, figura RX-3) | [`controlRX_PS2.v`](Verilog/Recepcion_verilog/controlRX_PS2.v) |
| Camino de datos (figura RX-2) | [`datapathRX_PS2.v`](Verilog/Recepcion_verilog/datapathRX_PS2.v) |
| Módulo superior | [`RX_PS2.v`](Verilog/Recepcion_verilog/RX_PS2.v) |
| Banco de pruebas | [`RX_PS2_TB.v`](Verilog/Recepcion_verilog/RX_PS2_TB.v) |
| Codificación de estados | [`estados.txt`](Verilog/Recepcion_verilog/estados.txt) |
 
Codificación de estados de la FSM de recepción: `START = 000`, `NEG_CLK = 001`, `DEC_SH = 010`, `POS_CLK = 011`, `COMP_BITC = 100`, `COMP_PAR = 101`, `ST_ERROR = 110`, `DONE = 111`.
 
Simulación: desde `Verilog/Recepcion_verilog/` ejecutar `make sim`.
 
El flujo principal (FP-1 a FP-3) aún no tiene implementación en RTL.
 
