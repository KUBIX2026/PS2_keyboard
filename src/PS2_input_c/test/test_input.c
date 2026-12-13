/* Pruebas en el PC de la capa input (sin hardware): el teclado se simula con
 * hw_ps2_buttons() falsa y la ISR con input_irq_sample(). */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include "../src/input.h"

static uint8_t mock;
uint8_t hw_ps2_buttons(void) { return mock; }

static uint8_t other;
static uint8_t other_source(void) { return other; }

static int cb_calls;
static uint8_t cb_pressed, cb_released, cb_held;
static int cb_total_calls;
static uint8_t cb_acc_pressed, cb_acc_released;
static void on_change(uint8_t p, uint8_t r, uint8_t h)
{
    ++cb_calls; ++cb_total_calls;
    cb_pressed = p; cb_released = r; cb_held = h;
    cb_acc_pressed |= p; cb_acc_released |= r;
}

static int fails;
#define CHECK(cond, msg) do { if (!(cond)) { ++fails; printf("FALLA: %s (linea %d)\n", msg, __LINE__); } } while (0)
#define EXPECT(h, p, r, msg) do { \
    CHECK(input_held() == (h) && input_pressed() == (p) && input_released() == (r), msg); \
    if (!(input_held() == (h) && input_pressed() == (p) && input_released() == (r))) \
        printf("   held=%02x pressed=%02x released=%02x, esperado %02x %02x %02x\n", \
               input_held(), input_pressed(), input_released(), (unsigned)(h), (unsigned)(p), (unsigned)(r)); \
} while (0)

int main(void)
{
    /* 1. estado inicial */
    mock = 0; input_set_source(NULL); input_init(); input_update();
    EXPECT(0, 0, 0, "sin teclas");

    /* 2. presionar y mantener */
    mock = INPUT_A; input_update();
    EXPECT(INPUT_A, INPUT_A, 0, "A presionada");
    input_update();
    EXPECT(INPUT_A, 0, 0, "A mantenida: el borde no se repite");

    /* 3. soltar */
    mock = 0; input_update();
    EXPECT(0, 0, INPUT_A, "A soltada");
    input_update();
    EXPECT(0, 0, 0, "reposo");

    /* 4. varias teclas, soltar una */
    mock = INPUT_A | INPUT_RIGHT; input_update();
    EXPECT(INPUT_A | INPUT_RIGHT, INPUT_A | INPUT_RIGHT, 0, "A+Derecha");
    mock = INPUT_RIGHT; input_update();
    EXPECT(INPUT_RIGHT, 0, INPUT_A, "suelta A, mantiene Derecha");

    /* 5. consultas por mascara */
    mock = INPUT_A | INPUT_B; input_update();
    CHECK(input_is_down(INPUT_A | INPUT_B), "is_down(A|B)");
    CHECK(!input_is_down(INPUT_A | INPUT_START), "is_down exige todas");
    CHECK(!input_is_down(0), "is_down(0) es falso");
    CHECK(input_was_pressed(INPUT_A | INPUT_START), "was_pressed(A|Start)");
    CHECK(!input_was_pressed(INPUT_START), "was_pressed(Start) falso");
    mock = 0; input_update();
    CHECK(input_was_released(INPUT_B), "was_released(B)");
    CHECK(!input_was_released(INPUT_START), "was_released(Start) falso");

    /* 6. una tecla ya presionada al iniciar no cuenta como pulsacion */
    mock = INPUT_START; input_init(); input_update();
    EXPECT(INPUT_START, 0, 0, "base al iniciar");
    mock = 0; input_update();

    /* 7. otra fuente (control de NES, etc.) */
    other = INPUT_UP; input_set_source(other_source); input_init(); other = INPUT_UP | INPUT_B; input_update();
    EXPECT(INPUT_UP | INPUT_B, INPUT_B, 0, "fuente alterna");
    input_set_source(NULL); mock = 0; input_init(); input_update();
    EXPECT(0, 0, 0, "vuelve al teclado");

    /* 8. pulsacion mas corta que un cuadro: solo la ve la interrupcion */
    mock = 0; input_init(); input_update();
    mock = INPUT_B; input_irq_sample();
    mock = 0;       input_irq_sample();
    input_update();
    EXPECT(0, INPUT_B, INPUT_B, "toque corto con ISR");
    input_update();
    EXPECT(0, 0, 0, "el toque corto se consume una vez");

    /* 9. sondeo + ISR sobre el mismo cambio: no se cuenta doble */
    mock = INPUT_A; input_irq_sample(); input_update();
    EXPECT(INPUT_A, INPUT_A, 0, "mismo cambio por ISR y sondeo");
    input_update();
    EXPECT(INPUT_A, 0, 0, "sin repeticion");
    mock = 0; input_irq_sample(); input_update();
    EXPECT(0, 0, INPUT_A, "soltar por ISR y sondeo");

    /* 10. aleatoria: cada cambio llega a la ISR; se compara con un modelo */
    mock = 0; input_init(); input_update();
    srand(1234);
    uint8_t m_press = 0, m_rel = 0, last = 0;
    for (int step = 0; step < 200000; ++step) {
        int n = rand() % 4;                         /* 0..3 cambios entre updates */
        for (int k = 0; k < n; ++k) {
            uint8_t nv = (uint8_t)(rand() & 0xff);
            if (rand() % 2) nv = (uint8_t)(last ^ (1u << (rand() % 8)));
            m_press |= (uint8_t)(nv & ~last);
            m_rel   |= (uint8_t)(~nv & last);
            last = nv; mock = nv; input_irq_sample();
        }
        input_update();
        if (input_held() != last || input_pressed() != m_press || input_released() != m_rel) {
            ++fails;
            printf("FALLA aleatoria paso %d: held=%02x/%02x pressed=%02x/%02x released=%02x/%02x\n", step,
                   input_held(), last, input_pressed(), m_press, input_released(), m_rel);
            break;
        }
        m_press = m_rel = 0;
    }

    /* 11. callback: una llamada por cambio real, nunca por repeticiones */
    mock = 0; input_set_callback(NULL); input_init(); input_update();
    input_set_callback(on_change);
    cb_calls = 0;
    mock = INPUT_A; input_irq_sample();
    CHECK(cb_calls == 1 && cb_pressed == INPUT_A && cb_released == 0 && cb_held == INPUT_A, "callback al presionar");
    for (int k = 0; k < 5; ++k) input_irq_sample();            /* repeticiones: mismo estado */
    CHECK(cb_calls == 1, "las repeticiones no llaman al callback");
    mock = INPUT_A | INPUT_UP; input_irq_sample();
    CHECK(cb_calls == 2 && cb_pressed == INPUT_UP && cb_released == 0 && cb_held == (INPUT_A | INPUT_UP), "callback: se suma Arriba");
    mock = INPUT_UP | INPUT_B; input_irq_sample();             /* suelta A y presiona B a la vez */
    CHECK(cb_calls == 3 && cb_pressed == INPUT_B && cb_released == INPUT_A && cb_held == (INPUT_UP | INPUT_B), "un solo callback con presionada y soltada");
    mock = 0; input_irq_sample();
    CHECK(cb_calls == 4 && cb_pressed == 0 && cb_released == (INPUT_UP | INPUT_B) && cb_held == 0, "callback al soltar todo");
    input_update();                                            /* el callback no altera los bordes del update */
    CHECK(input_was_pressed(INPUT_A | INPUT_UP | INPUT_B) && input_was_released(INPUT_A | INPUT_UP | INPUT_B), "update sigue viendo los bordes");
    input_set_callback(NULL);
    cb_calls = 0; mock = INPUT_START; input_irq_sample();
    CHECK(cb_calls == 0, "sin callback no se llama");
    mock = 0; input_irq_sample(); input_update();

    /* 12. aleatoria con callback: las llamadas acumulan exactamente los bordes */
    mock = 0; input_set_callback(NULL); input_init(); input_update();
    input_set_callback(on_change);
    srand(99);
    last = 0; cb_total_calls = 0;
    int changes = 0;
    for (int step = 0; step < 200000; ++step) {
        uint8_t nv = (uint8_t)(last ^ ((rand() % 3 == 0) ? 0 : (1u << (rand() % 8))));  /* 1/3 repeticiones */
        if (nv != last) ++changes;
        m_press = (uint8_t)(nv & ~last); m_rel = (uint8_t)(~nv & last);
        cb_calls = 0; cb_acc_pressed = cb_acc_released = 0;
        last = nv; mock = nv; input_irq_sample();
        if (cb_calls > 1 || cb_acc_pressed != m_press || cb_acc_released != m_rel || (cb_calls && cb_held != nv)) {
            ++fails; printf("FALLA callback aleatorio paso %d\n", step); break;
        }
    }
    CHECK(cb_total_calls == changes, "una llamada por cada cambio real, ninguna por repeticion");
    input_set_callback(NULL);

    if (fails == 0) printf("PASS: input (estado, bordes, mascaras, fuentes, ISR, callback, aleatorias)\n");
    else            printf("FALLAS: %d\n", fails);
    return fails != 0;
}
