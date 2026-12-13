#include "input.h"

/* Driver del periferico PS/2 (libfemtorv/hwps2.c). */
extern uint8_t hw_ps2_buttons(void);

/* Sin inicializadores: todo en .bss (el arranque solo limpia .bss). */
static input_source_fn source;                /* NULL = teclado PS/2 */

static uint8_t held_now;                      /* resultado del ultimo input_update */
static uint8_t pressed_now;
static uint8_t released_now;

static volatile uint8_t irq_prev;             /* ultimo estado visto por la ISR */
static volatile uint8_t latch_pressed;        /* bordes capturados por la ISR */
static volatile uint8_t latch_released;
static input_callback_fn volatile callback;   /* NULL = sin callback */

#ifdef __riscv
/* Seccion critica contra la ISR. La interrupcion queda retenida mientras
 * esta deshabilitada y se atiende al restaurar: no se pierde ningun aviso. */
static inline uint32_t irq_off(void)
{
    uint32_t old;
    __asm__ volatile ("csrrci %0, mstatus, 8" : "=r"(old) :: "memory");
    return old;
}
static inline void irq_restore(uint32_t old)
{
    if (old & 8u)
        __asm__ volatile ("csrsi mstatus, 8" ::: "memory");
}
#else
static inline uint32_t irq_off(void) { return 0; }
static inline void irq_restore(uint32_t old) { (void)old; }
#endif

static uint8_t read_source(void)
{
    return source ? source() : hw_ps2_buttons();
}

void input_set_source(input_source_fn fn)
{
    source = fn;
}

void input_init(void)
{
    uint32_t sr = irq_off();
    held_now       = read_source();   /* estado actual como base: no genera "pressed" */
    irq_prev       = held_now;
    pressed_now    = 0;
    released_now   = 0;
    latch_pressed  = 0;
    latch_released = 0;
    irq_restore(sr);
}

void input_update(void)
{
    uint32_t sr = irq_off();
    uint8_t now  = read_source();
    uint8_t prev = held_now;
    pressed_now    = (uint8_t)((now & ~prev) | latch_pressed);
    released_now   = (uint8_t)((~now & prev) | latch_released);
    latch_pressed  = 0;
    latch_released = 0;
    held_now       = now;
    irq_restore(sr);
}

uint8_t input_held(void)     { return held_now; }
uint8_t input_pressed(void)  { return pressed_now; }
uint8_t input_released(void) { return released_now; }

int input_is_down(uint8_t mask)
{
    return mask != 0 && (held_now & mask) == mask;
}

int input_was_pressed(uint8_t mask)  { return (pressed_now & mask) != 0; }
int input_was_released(uint8_t mask) { return (released_now & mask) != 0; }

void input_set_callback(input_callback_fn fn)
{
    uint32_t sr = irq_off();
    callback = fn;
    irq_restore(sr);
}

void input_irq_sample(void)
{
    uint8_t now = read_source();
    uint8_t prev = irq_prev;
    if (now == prev)                       /* repeticion de una tecla: no hay cambio */
        return;
    uint8_t up   = (uint8_t)(now & ~prev);
    uint8_t down = (uint8_t)(~now & prev);
    latch_pressed  |= up;
    latch_released |= down;
    irq_prev = now;
    input_callback_fn cb = callback;
    if (cb)
        cb(up, down, now);
}

#ifdef __riscv
static void __attribute__((interrupt("machine"), aligned(4))) input_isr(void)
{
    input_irq_sample();
}

void input_irq_enable(void)
{
    irq_prev = read_source();
    __asm__ volatile ("csrw mtvec, %0" :: "r"(input_isr) : "memory");
    __asm__ volatile ("csrsi mstatus, 8" ::: "memory");
}
#endif
