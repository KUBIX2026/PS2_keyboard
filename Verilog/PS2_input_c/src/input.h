/*
 * input.h : capa de entrada para el juego. Independiente del dispositivo.
 *
 * El juego solo conoce un byte de botones en el orden del NES (el mismo de
 * out_RX del periferico PS/2). Cada dispositivo (teclado PS/2 hoy; control de
 * NES o mouse mas adelante) es una "fuente" que entrega ese byte.
 *
 * Uso tipico, una vez por cuadro:
 *
 *     input_init();
 *     input_irq_enable();            // opcional: no se pierde ninguna pulsacion
 *     for (;;) {
 *         input_update();
 *         if (input_was_pressed(INPUT_START)) ...
 *         if (input_is_down(INPUT_LEFT))      ...
 *     }
 */
#ifndef INPUT_H
#define INPUT_H

#include <stdint.h>

/* Botones, bit a bit, en el orden del NES. */
#define INPUT_A      (1u << 0)
#define INPUT_B      (1u << 1)
#define INPUT_SELECT (1u << 2)
#define INPUT_START  (1u << 3)
#define INPUT_UP     (1u << 4)
#define INPUT_DOWN   (1u << 5)
#define INPUT_LEFT   (1u << 6)
#define INPUT_RIGHT  (1u << 7)
#define INPUT_ALL    0xffu

/* Una fuente devuelve los botones presionados ahora (1 = presionado). */
typedef uint8_t (*input_source_fn)(void);

/* Fuente por defecto: teclado PS/2 (hw_ps2_buttons). */
void input_init(void);                     /* usa el teclado PS/2 y toma el estado actual como base */
void input_set_source(input_source_fn fn); /* otra fuente; NULL = teclado PS/2. Llamar antes de input_init */

/* Llamar UNA vez por cuadro. Actualiza held / pressed / released. */
void input_update(void);

uint8_t input_held(void);      /* botones presionados ahora */
uint8_t input_pressed(void);   /* botones que se presionaron desde el update anterior */
uint8_t input_released(void);  /* botones que se soltaron desde el update anterior */

int input_is_down(uint8_t mask);      /* 1 si TODOS los botones de mask estan presionados */
int input_was_pressed(uint8_t mask);  /* 1 si ALGUN boton de mask se presiono desde el update anterior */
int input_was_released(uint8_t mask); /* 1 si ALGUN boton de mask se solto desde el update anterior */

/*
 * Interrupcion (opcional). Sin ella la capa funciona por sondeo y una
 * pulsacion mas corta que un cuadro (presionar y soltar entre dos updates)
 * no se ve. Con ella cada cambio se registra y llega al siguiente update.
 *
 * input_irq_sample() es lo que hace la ISR; se expone por si el programa ya
 * tiene su propia rutina de interrupcion y prefiere llamarla desde alli.
 */
void input_irq_sample(void);
#ifdef __riscv
void input_irq_enable(void);   /* instala la ISR (mtvec) y habilita interrupciones */
#endif

#endif /* INPUT_H */
