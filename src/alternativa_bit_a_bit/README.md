# Receptor PS/2 bit a bit con bus listo

Variante del receptor del periférico PS/2 que lee la trama **bit a bit**, corta la trama en el instante en que un bit tarda demasiado y solo se arma cuando el bus está **listo** (CLK y DATA en alto). Esta carpeta es autocontenida: **no modifica** los archivos de `Verilog/FemtoRV32_PS2/.../cores/ps2/`. Usa de allí el flujo (`PS2_FLUJO`), el identificador de trama y el periférico tal como están y solo reemplaza el receptor.

## Contenido

| Ruta | Descripción |
| :-- | :-- |
| `rtl/RX_PS2.v` | Módulo superior del receptor (mismos puertos que el de `cores/ps2`, parámetro `AV`) |
| `rtl/controlRX_PS2.v` | FSM de control de 8 estados (`START` espera el bus listo) |
| `rtl/datapathRX_PS2.v` | Camino de datos: registro de desplazamiento, paridad, contador de bits, comparadores y el bloque `LISTO` |
| `rtl/TIMEOUT_PS2.v`, `controlTIMEOUT_PS2.v`, `datapathTIMEOUT_PS2.v` | *Watchdog* por bit (FSM paralela de 4 estados) |
| `tb/RX_PS2_TB.v` | Prueba del receptor solo |
| `tb/PS2_FLUJO_bit_TB.v` | Prueba del flujo completo: velocidades, bit lento, glitches, reset, reloj atascado |
| `Makefile` | Simulaciones y utilidades (ver abajo) |

## Uso

```bash
cd Verilog/PS2_rx_bit_a_bit
make test               # todo: RX, flujo, periférico, corte por bit (AV=36 y AV=2700)
make sim_rx             # solo el receptor
make wave_rx            # abre GTKWave con la última simulación del receptor
make usar_en_soc        # copia este RX a cores/ps2/Recepcion_verilog para compilar la placa
make restaurar_soc      # devuelve esos archivos a la versión de git
```

Para la placa: `make usar_en_soc`, luego `make configure_tang_nano_9k_ps2` en `.../test_peripherals/rtl/`, y al terminar `make restaurar_soc`. No hagas commit entre medias salvo que el equipo decida adoptarlo.

## Qué cambia respecto del receptor de `cores/ps2`

| Antes | Ahora |
| :-- | :-- |
| El timeout medía la **trama completa** (`12·AV`). Un bit lento solo se notaba al final. | Mide el tiempo **entre dos flancos** de `CLK_PS2` (límite `AV`). Un bit lento corta la trama en ese instante. |
| Tras abortar, el RX se volvía a armar de inmediato y tomaba los bits restantes de la misma trama como una trama nueva (desfase). | Tras un corte, el RX no se arma hasta que el bus esté en reposo: `CLK=1` y `DATA=1` durante `AV` ciclos. |
| Recepción armada siempre. | Armada solo con el bus **listo**: `CLK=1` y `DATA=1` estables `T_LISTO` ciclos (4). |

Con 27 MHz y teclado de 10 kHz (`AV = 2700`): límite por bit 100 µs (la fase legal más larga dura 50 µs) y reposo tras corte 100 µs. La trama sigue siendo de 11 bits.

### Control RX (mismos 8 estados y codificación)

| Estado | Transición |
| :-- | :-- |
| `START` | `RST_DP = 1`. Si `LISTO` → `NEG_CLK`. Tras un `TOUT` se exige `REPOSO` en lugar de `LISTO`. |
| `NEG_CLK` | `TOUT = 1` → `ST_ERROR` (`ERROR = 1`, `RST_DP = 1`) · `CLK_PS2 = 0` → `DEC_SH` · si no, se queda |
| `DEC_SH` | → `POS_CLK` |
| `POS_CLK` | `TOUT = 1` → `ST_ERROR` (`ERROR = 1`, `RST_DP = 1`) · `CLK_PS2 = 1` → `COMP_BITC` · si no, se queda |
| `COMP_BITC` | `OK_1 = 1` → `COMP_PAR` · si no → `NEG_CLK` |
| `COMP_PAR` | `OK_2 = 1` → `DONE` · si no → `ST_ERROR` (`ERROR = 1`, sin reposo largo) |
| `ST_ERROR` | → `DONE` |
| `DONE` | `DONE = 1` → `START` |

Entradas nuevas del control: `LISTO`, `REPOSO`, `TOUT`.

### Camino de datos RX

Bloque nuevo **LISTO**: contador `idle_cnt` que cuenta ciclos seguidos con `CLK_PS2 = 1` y `DATA = 1` y se pone a 0 cuando uno baja. Dos comparadores: `LISTO = (idle_cnt ≥ 4)` y `REPOSO = (idle_cnt = AV)`. Solo lo limpia el reset (no `RST_DP`). Tras el reset arranca en `T_LISTO`: el bus se da por listo.

<p align="center">
  <img src="../../Imagenes/diagrama_ps2-logica bit a bit.drawio (1).png" alt="Diagrama de recepción bit a bit">
</p>

### FSM TIMEOUT (4 estados; entradas `CLK_PS2`, `COMP11`, `COMP_TCOUNT`; salidas `RST_T`, `DEC_T`, `TOUT`)

| Estado | Transición |
| :-- | :-- |
| `ESPERA` | Sin trama (`COMP11 = 1`): contador recargado. `COMP11 = 0` → `BAJO` o `ALTO` según `CLK_PS2` |
| `BAJO` | `COMP11 = 1` → `ESPERA` · `CLK_PS2 = 1` → recarga y `ALTO` · `T_COUNT = 0` → `ST_ERROR` (`TOUT = 1`) |
| `ALTO` | `COMP11 = 1` → `ESPERA` · `CLK_PS2 = 0` → recarga y `BAJO` · `T_COUNT = 0` → `ST_ERROR` (`TOUT = 1`) |
| `ST_ERROR` | `TOUT = 1` hasta que el RX limpie la trama (`COMP11 = 1`) → `ESPERA` |

## Límite conocido

Si el teclado mantiene `CLK = 1` y `DATA = 1` durante `AV` ciclos a mitad de trama, eso es idéntico a un bus en reposo. El RX se arma de nuevo y el resto de la trama se interpreta como una trama nueva, que casi siempre falla por paridad o formato (evento con `ERROR = 1`, que el flujo descarta). Un teclado real no hace eso. Un atasco con `DATA = 0` o con `CLK` en bajo sí se corta limpio.

## Relación con el `WAIT_IDLE` del flujo

El flujo de `cores/ps2` también espera reposo (`WAIT_IDLE`) tras un error y mantiene el RX en reset mientras tanto. Ambos mecanismos conviven sin conflicto en todas las pruebas; este RX ya garantiza el reposo por sí mismo, así que el del flujo queda como respaldo.

## Pruebas

| Prueba | Resultado |
| :-- | :-- |
| `make sim_rx` | PASS |
| `make sim_flujo`, `make sim_per` (testbenches de `cores/ps2`, sin modificar) | PASS |
| `make sim_timeout` (AV=36), `make sim_timeout_real` (AV=2700) | PASS |
| `soc_ps2_irq_TB` (SoC completo con firmware) | PASS, UART `01 00 08 00` |
| Yosys `proc; opt; check -assert` | sin advertencias ni latches |

`RX_PS2_TB` falla contra el receptor anterior: el bit lento se cortaba 184–204 ciclos tarde y se aceptaba un byte erróneo.

Pendiente: síntesis completa y *place & route* para la Tang Nano 9K (frecuencia máxima y LUTs) y prueba con teclado real.
