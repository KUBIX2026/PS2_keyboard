#ifndef PS2_REGISTERS_H
#define PS2_REGISTERS_H

/*
 * ps2_registers.h - Mapa de registros MMIO del teclado PS/2.
 *
 * Base del periferico en el SOC de integracion (SOC_ps2.v): bloque
 * 0x0043_0000 - 0x0043_FFFF, seleccionado por mem_addr[31:16] == 0x0043.
 *
 * Todos los registros son de SOLO LECTURA: el teclado no recibe operandos.
 * Los offsets estan alineados a palabra (separacion de 4 bytes).
 */

#define PS2_BASE            0x00430000u

/* Offsets de registro (en bytes). */
#define PS2_BUTTONS         0x00u   /* Lectura: estado de los 8 botones  */
#define PS2_STATUS          0x04u   /* Lectura: bit0 = data_ready        */

/* Mascaras del registro PS2_BUTTONS (bit=1 => tecla presionada). */
#define PS2_BTN_A           0x01u
#define PS2_BTN_B           0x02u
#define PS2_BTN_SELECT      0x04u
#define PS2_BTN_START       0x08u
#define PS2_BTN_UP          0x10u
#define PS2_BTN_DOWN        0x20u
#define PS2_BTN_LEFT        0x40u
#define PS2_BTN_RIGHT       0x80u

/* Mascaras del registro PS2_STATUS. */
#define PS2_STATUS_READY    0x01u   /* 1 => cambio/llego un byte nuevo   */

#endif /* PS2_REGISTERS_H */
