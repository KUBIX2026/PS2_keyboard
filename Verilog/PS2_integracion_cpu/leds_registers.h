#ifndef LEDS_REGISTERS_H
#define LEDS_REGISTERS_H

/*
 * leds_registers.h - Mapa de registros MMIO del periferico de LEDs.
 *
 * Base en el SOC de integracion con CPU+PS/2+LEDs (SOC_ps2_leds.v): bloque
 * 0x0044_0000 - 0x0044_FFFF, seleccionado por mem_addr[31:16] == 0x0044.
 *
 * Registro de SOLO ESCRITURA: la CPU escribe el patron de 6 LEDs. Los bits
 * altos se ignoran (solo importan los 6 menos significativos).
 */

#define LEDS_BASE           0x00440000u

/* Offset del registro (en bytes). */
#define LEDS_DATA           0x00u   /* Escritura: {26'b0, leds[5:0]}     */

/* Mascaras de LED individuales (LED0 = izquierda ... LED5 = derecha). */
#define LED0                0x01u
#define LED1                0x02u
#define LED2                0x04u
#define LED3                0x08u
#define LED4                0x10u
#define LED5                0x20u

#endif /* LEDS_REGISTERS_H */
