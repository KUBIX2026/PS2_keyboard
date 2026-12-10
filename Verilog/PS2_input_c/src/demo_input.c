/* Programa de prueba de la capa input.
 *  - Los eventos llegan por callback desde la interrupcion (solo cuando una
 *    tecla cambia de verdad; las repeticiones de una tecla mantenida no).
 *  - El programa principal los saca de una cola y los imprime por UART.
 *  - El sondeo con input_update() sigue disponible (aqui: A+B juntas). */
#include <femtostdlib.h>
#include "input.h"

#ifndef FRAME_DELAY
#define FRAME_DELAY 100000u   /* espera entre cuadros (~16 ms a 27 MHz, aprox.) */
#endif

enum { QUEUE_SIZE = 8 };      /* potencia de 2 */
static volatile uint8_t q_pressed[QUEUE_SIZE];
static volatile uint8_t q_released[QUEUE_SIZE];
static volatile uint8_t q_head, q_tail;
static volatile uint32_t q_lost;

static const char *const names[] = {
    "A", "B", "Select", "Start", "Arriba", "Abajo", "Izquierda", "Derecha"
};

/* Corre dentro de la interrupcion: solo anota el evento. */
static void on_change(uint8_t pressed, uint8_t released, uint8_t held)
{
    (void)held;
    uint8_t next = (uint8_t)((q_head + 1u) & (QUEUE_SIZE - 1u));
    if (next == q_tail) {         /* cola llena: se descarta y se cuenta */
        ++q_lost;
        return;
    }
    q_pressed[q_head]  = pressed;
    q_released[q_head] = released;
    q_head = next;
}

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
    input_set_callback(on_change);
    input_irq_enable();
    print_string("INPUT PS2\r\n");

    uint32_t notified = 0;
    for (;;) {
        input_update();
        if (input_is_down(INPUT_A | INPUT_B))
            print_string("A+B juntas\r\n");

        while (q_tail != q_head) {
            report(q_pressed[q_tail],  " presionada\r\n");
            report(q_released[q_tail], " soltada\r\n");
            q_tail = (uint8_t)((q_tail + 1u) & (QUEUE_SIZE - 1u));
        }
        if (q_lost != notified) {
            notified = q_lost;
            print_string("OVF\r\n");
        }

        for (volatile uint32_t i = 0; i < FRAME_DELAY; ++i)
            ;
    }
}
