/*
 * ps2_leds.c - Firmware de la integracion CPU + PS/2 + LEDs (opcion A).
 *
 * Bucle principal:
 *   1. lee el registro de botones del teclado PS/2 (MMIO, 0x0043_0000);
 *   2. calcula el patron de 6 LEDs con el MISMO mapeo que leds_ctrl.v del
 *      demo original (A y B comparten LEDs con las flechas/Start/Select);
 *   3. escribe el patron en el registro de LEDs (MMIO, 0x0044_0000).
 *
 * Toda la "inteligencia" (mapeo tecla -> LED) vive en software: los LEDs no
 * estan cableados al teclado, los controla la CPU. Eso es lo que prueba la
 * integracion con el procesador en la FPGA.
 */

#include <stdint.h>
#include "../ps2_registers.h"
#include "../leds_registers.h"

/* Mapeo tecla -> LED, identico a fpga_leds_verilog/leds_ctrl.v.
 * LED0 = extremo izquierdo ... LED5 = extremo derecho.
 *   LED0 = Left  o A      LED3 = Down
 *   LED1 = Right o A      LED4 = Start  o B
 *   LED2 = Up             LED5 = Select o B
 */
static uint8_t map_buttons_to_leds(uint8_t b)
{
    uint8_t leds = 0;
    if ((b & PS2_BTN_LEFT)   || (b & PS2_BTN_A)) leds |= LED0;
    if ((b & PS2_BTN_RIGHT)  || (b & PS2_BTN_A)) leds |= LED1;
    if ( b & PS2_BTN_UP )                        leds |= LED2;
    if ( b & PS2_BTN_DOWN )                      leds |= LED3;
    if ((b & PS2_BTN_START)  || (b & PS2_BTN_B)) leds |= LED4;
    if ((b & PS2_BTN_SELECT) || (b & PS2_BTN_B)) leds |= LED5;
    return leds;
}

int main(void)
{
    volatile uint32_t *ps2  = (volatile uint32_t *)PS2_BASE;
    volatile uint32_t *leds = (volatile uint32_t *)LEDS_BASE;

    for (;;) {
        uint8_t buttons = (uint8_t)(ps2[PS2_BUTTONS / 4] & 0xFFu);
        leds[LEDS_DATA / 4] = map_buttons_to_leds(buttons);
    }

    return 0;
}
