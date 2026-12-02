/* Linker script del firmware de prueba PS/2.
 *
 * El reset de FemtoRV32 salta a 0x00000000 (RESET_ADDR), asi que 'start' debe
 * quedar al principio de la BRAM. La RAM del SOC (bram.v) tiene 2048 palabras
 * de 32 bits = 0x2000 bytes.
 */
MEMORY {
    BRAM (RWX) : ORIGIN = 0x0000, LENGTH = 0x2000   /* 8 KB */
}
SECTIONS
{
    .text : {
        . = ALIGN(4);
        *(.text)        /* 'start' primero por el orden de enlace */
        *(.text*)
    } >BRAM
    .rodata : { . = ALIGN(4); *(.rodata*) } >BRAM
    .data   : { . = ALIGN(4); *(.data*)   } >BRAM
    .bss    : { . = ALIGN(4); *(.bss*)    } >BRAM
    /DISCARD/ : { *(.comment) *(.riscv.attributes) }
}
