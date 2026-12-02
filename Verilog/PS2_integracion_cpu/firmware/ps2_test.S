#============================================================================
# ps2_test.S - Firmware de prueba de la integracion del teclado PS/2.
#
# Lee en bucle el registro PS2_BUTTONS del periferico (MMIO) y guarda el
# valor en la palabra de RAM en la direccion 0x40 (word 16), que el
# testbench SOC_ps2_TB observa por acceso jerarquico.
#
# Reemplaza al antiguo asm_gen.py: ahora el firmware se genera con la
# toolchain RISC-V real (gcc + objcopy), igual que el resto del proyecto.
#
# Mapa (debe coincidir con ps2_registers.h y SOC_ps2.v):
#   PS2_BASE    = 0x00430000
#   PS2_BUTTONS = PS2_BASE + 0x00
#============================================================================

    .equ PS2_BASE,    0x00430000
    .equ PS2_BUTTONS, 0x00          # offset del registro de botones
    .equ RAM_RESULT,  0x40          # palabra de RAM observada por el TB (word 16)

    .section .text
    .globl start
start:
    li   sp, 0x400                  # pila al final del area baja de la BRAM
    li   a0, PS2_BASE               # a0 = base del periferico PS/2
loop:
    lw   a1, PS2_BUTTONS(a0)        # a1 = MEM[PS2_BUTTONS]  (lectura MMIO)
    sw   a1, RAM_RESULT(x0)         # MEM[16] = a1           (guarda en RAM)
    j    loop                       # re-lee continuamente
