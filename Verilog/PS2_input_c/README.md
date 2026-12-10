# Capa de entrada `input` (C)

Capa en C que usará el juego para leer los botones. No modifica ningún archivo de otros: se apoya en el driver que ya existe (`hw_ps2_buttons()` de `libfemtorv/hwps2.c`) y compila con sus fuentes.

## Idea

El juego solo conoce **un byte de botones en el orden del NES** (el mismo de `out_RX`): A, B, Select, Start, Arriba, Abajo, Izquierda, Derecha. Cada dispositivo es una *fuente* que entrega ese byte. Hoy la fuente es el teclado PS/2. Un control de NES o un mouse serían otras fuentes, sin cambiar el juego (`input_set_source`).

`PS2_DONE` (`hw_ps2_done`) no se usa para saber qué botón está presionado: es un pulso de ~1 µs que avisa de una tecla nueva. El estado permanente está en `PS2_BUTTONS`, y los bordes (se presionó / se soltó) se calculan en C.

## API (`src/input.h`)

```c
input_init();                     // fuente = teclado PS/2; el estado actual es la base
input_irq_enable();               // opcional (solo RISC-V): no se pierde ninguna pulsacion

for (;;) {                        // una vez por cuadro
    input_update();
    if (input_was_pressed(INPUT_START)) ...
    if (input_is_down(INPUT_LEFT))      ...
    if (input_is_down(INPUT_A | INPUT_B)) ...   // las dos a la vez
}
```

| Función | Devuelve |
| :-- | :-- |
| `input_held()` | botones presionados ahora |
| `input_pressed()` | botones que se presionaron desde el `update` anterior |
| `input_released()` | botones que se soltaron desde el `update` anterior |
| `input_is_down(mask)` | 1 si **todos** los de `mask` están presionados |
| `input_was_pressed(mask)` / `input_was_released(mask)` | 1 si **alguno** de `mask` cambió |
| `input_set_source(fn)` | cambia la fuente (`NULL` = teclado PS/2) |
| `input_set_callback(fn)` | `fn(pressed, released, held)` se llama desde la interrupción **una vez por cada cambio real** (`NULL` lo desactiva) |
| `input_irq_sample()` | lo que hace la ISR; úsala desde tu propia rutina de interrupción |

Sin interrupción, una pulsación más corta que un cuadro (presionar y soltar entre dos `update`) no se ve. Con `input_irq_enable()` cada cambio queda registrado y llega al siguiente `update`. La interrupción del SoC queda retenida mientras `update` corre, así que no se pierde ningún aviso.

## Interrupción por cambio de estado

El periférico PS/2 levanta la interrupción con **cada tecla aceptada**, incluidas las repeticiones de una tecla mantenida (el teclado reenvía su código varias veces por segundo). `input_irq_sample()` compara con el último estado y **no hace nada si no cambió nada**: no anota bordes y no llama al callback. El filtro está en software (cada interrupción espuria cuesta unos microsegundos) y no requiere tocar el hardware de nadie.

```c
static void on_change(uint8_t pressed, uint8_t released, uint8_t held)
{
    /* Corre DENTRO de la interrupcion: corta. Anota un evento o activa un indicador. */
}

input_init();
input_set_callback(on_change);
input_irq_enable();
```

Un solo cambio puede traer varios botones a la vez (por ejemplo, soltar A y presionar B en la misma tecla compuesta), y llega en una sola llamada con las dos máscaras. Reglas del callback: no imprimir, no esperar y no llamar a `input_update()` desde allí. `src/demo_input.c` muestra el patrón recomendado: el callback mete el evento en una cola de 8 entradas y el programa principal lo imprime.

Si en el futuro el hardware solo levanta la interrupción ante cambios reales (comparando `out_RX` antes y después de escribir), este filtro seguirá funcionando igual y simplemente dejará de descartar repeticiones.

## Uso

```bash
cd Verilog/PS2_input_c
make test            # pruebas en el PC, sin hardware
make firmware        # programa de prueba para el SoC -> build/firmware.hex
make placa           # firmware + bitstream + carga a la Tang Nano 9K
make restaurar_placa # deja firmware.hex y build/ del SoC como estan en git
```

`make firmware` necesita `riscv64-unknown-elf-gcc` (otro prefijo: `make firmware CROSS=riscv64-elf`). El programa de prueba (`src/demo_input.c`) imprime por UART, a 57600 8N1, lo mismo que `test_ps2.c`: `Tecla Start presionada`, `Tecla A soltada`, y `A+B juntas`; los eventos llegan por el callback y `OVF` avisa si la cola de 8 se llena.

`make placa` reutiliza la síntesis del SoC sin modificar su Makefile: `build_tang_nano_9k_ps2` siempre recompila `test_ps2.c`, y con `MAKE=true` esa línea no hace nada y se usa el `firmware.hex` de este programa. Después de probar, corre `make restaurar_placa` y no hagas commit de `rtl/` en ese estado.

## Pruebas

| Prueba | Resultado |
| :-- | :-- |
| `make test`: estado, bordes, máscaras, fuente alterna, toque corto con ISR, sin doble conteo, callback (una llamada por cambio, ninguna por repetición, máscaras juntas) y 2 × 200 000 pasos aleatorios contra un modelo (con ASan y UBSan) | PASS |
| El filtro de repeticiones, desactivado a propósito, hace fallar las pruebas del callback | comprobado |
| `make firmware` con `-Wall -Wextra -Werror` y el linker del SoC | 1620 B de 4096 (40 %) |

No probado en la placa con teclado real.

## Notas de diseño

- Sin variables inicializadas: todo va en `.bss`, porque el arranque del SoC solo limpia `.bss`.
- La sección crítica usa `csrrci`/`csrsi` sobre `mstatus`, que el núcleo (`femtorv32_quark_un_irq.v`) implementa.
- Cabe en la BRAM de 4 KiB junto con el driver y la impresión por UART.
