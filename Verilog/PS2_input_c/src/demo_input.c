/* Programa de prueba de la capa input: muestra por UART las teclas que se
 * presionan y se sueltan, igual que test_ps2.c pero usando solo input.h. */
#include <femtostdlib.h>
#include "input.h"

#ifndef FRAME_DELAY
#define FRAME_DELAY 100000u   /* espera entre cuadros (~16 ms a 27 MHz, aprox.) */
#endif

static const char *const names[] = {
    "A", "B", "Select", "Start", "Arriba", "Abajo", "Izquierda", "Derecha"
};

static void report(uint8_t mask, const char *verb)
{
    for (unsigned bit = 0; bit < 8; ++bit) {
        if (mask & (1u << bit)) {
            print_string("Tecla ");
            print_string(names[bit]);
            print_string(verb);
        }
    }
}

int main(void)
{
    input_init();
    input_irq_enable();
    print_string("INPUT PS2\r\n");

    for (;;) {
        input_update();
        report(input_pressed(),  " presionada\r\n");
        report(input_released(), " soltada\r\n");
        if (input_is_down(INPUT_A | INPUT_B))
            print_string("A+B juntas\r\n");

        for (volatile uint32_t i = 0; i < FRAME_DELAY; ++i)
            ;
    }
}
