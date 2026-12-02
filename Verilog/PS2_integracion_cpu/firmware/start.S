#============================================================================
# start.S - Arranque minimo para el firmware en C (ps2_leds.c).
#
# El reset de FemtoRV32 salta a 0x00000000, asi que 'start' debe quedar al
# inicio de la BRAM (el linker script lo coloca primero). Inicializa la pila
# y llama a main(). Si main() retorna, se queda en un bucle.
#============================================================================
    .section .text.init, "ax"
    .globl start
start:
    li   sp, 0x2000          # pila al final de la BRAM (8 KB)
    call main
1:  j    1b
