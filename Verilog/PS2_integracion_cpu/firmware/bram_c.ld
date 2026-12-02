/* Linker script del firmware en C (ps2_leds.c + start.S).
 *
 * El reset de FemtoRV32 va a 0x00000000, por eso .text.init (start) debe ir
 * primero. La RAM del SOC (bram.v) tiene 2048 palabras de 32 bits = 0x2000 B.
 */
MEMORY {
    BRAM (RWX) : ORIGIN = 0x0000, LENGTH = 0x2000   /* 8 KB */
}
SECTIONS
{
    .text : {
        . = ALIGN(4);
        *(.text.init)       /* start, primero (direccion de reset 0x0000) */
        *(.text)
        *(.text*)
    } >BRAM
    .rodata : { . = ALIGN(4); *(.rodata*) *(.srodata*) } >BRAM
    .data   : { . = ALIGN(4); *(.data*)   *(.sdata*)   } >BRAM
    .bss    : { . = ALIGN(4); *(.bss*)    *(.sbss*) *(COMMON) } >BRAM
    /DISCARD/ : { *(.comment) *(.riscv.attributes) }
}
