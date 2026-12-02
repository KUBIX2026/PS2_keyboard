/*
 * hw_ps2.c - Controlador C del teclado PS/2 (periferico MMIO).
 *
 * El teclado PS/2 es un periferico de SOLO LECTURA: la CPU lee el estado de
 * los 8 botones (registro de botones estilo mando NES) y un bit "data_ready"
 * que indica que llego/cambio un byte desde el teclado.
 *
 * A diferencia de los perifericos aritmeticos (mult/div/sqrt), aqui NO hay
 * operandos de escritura ni pulso de init: el hardware (PS2_FLUJO) procesa la
 * trama PS/2 de forma autonoma y mantiene el registro de botones actualizado.
 *
 * Mapa de registros: ver ps2_registers.h.
 *
 * Para integrarlo en libfemtorv (opcional), seguir el procedimiento de
 * AGREGAR_PERIFERICO_A_LIBFEMTORV.md: copiar este .c y el prototipo a la
 * libreria, agregar el .o a OBJECTS y recompilar.
 */

#include <stdint.h>
#include "ps2_registers.h"

/*
 * ps2_read_buttons: devuelve el estado actual de los 8 botones.
 *
 * Bit i = 1 => boton i presionado; bit i = 0 => boton i soltado.
 * Usar las mascaras PS2_BTN_* de ps2_registers.h.
 */
uint8_t ps2_read_buttons(void)
{
    volatile uint32_t *ps2 = (volatile uint32_t *)PS2_BASE;
    return (uint8_t)(ps2[PS2_BUTTONS / 4] & 0xFFu);
}

/*
 * ps2_data_ready: 1 si hay un byte nuevo pendiente desde la ultima lectura.
 *
 * Leer PS2_STATUS limpia el bit en hardware, de modo que una llamada consume
 * el evento "dato nuevo".
 */
int ps2_data_ready(void)
{
    volatile uint32_t *ps2 = (volatile uint32_t *)PS2_BASE;
    return (int)(ps2[PS2_STATUS / 4] & PS2_STATUS_READY);
}

/*
 * ps2_pressed: 1 si el boton indicado por 'mask' (PS2_BTN_*) esta presionado.
 */
int ps2_pressed(uint8_t mask)
{
    return (ps2_read_buttons() & mask) ? 1 : 0;
}

/*
 * ps2_wait_buttons: espera (polling) a que haya un cambio de estado y
 * devuelve el nuevo registro de botones.
 *
 * NOTA: espera sin tiempo limite. Si se requiere deteccion de fallo, anadir
 * un contador de timeout como en AGREGAR_PERIFERICO_A_LIBFEMTORV.md.
 */
uint8_t ps2_wait_buttons(void)
{
    while (!ps2_data_ready())
        ;
    return ps2_read_buttons();
}
