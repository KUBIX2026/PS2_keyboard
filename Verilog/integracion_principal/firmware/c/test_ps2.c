#include <femtostdlib.h>

/* Un productor (ISR) y un consumidor (main). Cada entrada conserva el estado
 * completo. Con la cola llena se descarta el cambio nuevo y se avisa por UART. */
enum { QUEUE_SIZE = 16 };
static volatile uint8_t events[QUEUE_SIZE];
static volatile uint8_t head, tail;
static volatile uint32_t lost;
static uint8_t previous;

static void __attribute__((interrupt("machine"), aligned(4))) ps2_irq(void)
{
    uint8_t state = hw_ps2_buttons();
    if (state == previous)
        return;
    previous = state;
    uint8_t next = (head + 1u) % QUEUE_SIZE;
    if (next == tail) {
        ++lost;
        return;
    }
    events[head] = state;
    head = next;
}

static void print_changes(uint8_t before, uint8_t state)
{
    static const char *const names[] = {
        "A", "B", "Select", "Start", "Arriba", "Abajo", "Izquierda", "Derecha"
    };
    for (unsigned bit = 0; bit < 8; ++bit) {
        uint8_t mask = 1u << bit;
        if ((before ^ state) & mask) {
            print_string("Tecla ");
            print_string(names[bit]);
            print_string((state & mask) ? " presionada\r\n" : " soltada\r\n");
        }
    }
}

int main(void)
{
    __asm__ volatile ("csrw mtvec, %0" :: "r"(ps2_irq) : "memory");
    __asm__ volatile ("csrsi mstatus, 8" ::: "memory");
    print_string("PS2 IRQ\r\n");
    uint8_t displayed = 0;
    uint32_t notified = 0;
    for (;;) {
        uint32_t dropped = lost;
        if (dropped != notified) {
            notified = dropped;
            print_string("OVF\r\n");
        }
        if (tail != head) {
            uint8_t state = events[tail];
            tail = (tail + 1u) % QUEUE_SIZE;
            print_changes(displayed, state);
            displayed = state;
        }
    }
}
