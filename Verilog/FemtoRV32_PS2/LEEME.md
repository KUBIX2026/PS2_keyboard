# Teclado PS/2 v4 con interrupciones en FemtoRV32
Abre `digital_UN/docs/integracion_ps2_femtorv.html` después de extraer el paquete. Los enlaces abren las fuentes locales. La carpeta contiene las dependencias del objetivo PS/2 de la Tang Nano 9K, basado en cicamargoba/digital_UN, revisión 57dcdec2829b98b078d56297f6f961fdf2d7464d.

## Probar desde Linux
Desde `digital_UN/basic_circuits/test_peripherals/rtl`, con Icarus Verilog 12.0 (primero en PATH para la simulación), GNU Make, el compilador riscv64-unknown-elf y OSS CAD Suite en PATH:

    make -C cores/ps2 sim sim_per WAVES=0
    make sim_ps2_irq
    make build_tang_nano_9k_ps2

El último objetivo sintetiza, enruta y genera el bitstream. Una copia ya construida está en `resultados/soc_ps2_tang_nano_9k.fs`. El HEX, el ELF y el informe de temporización corresponden a la misma construcción. El generador de HEX incluido por el repositorio es para Linux x86-64; sus fuentes están en firmware/firmware_words_src.

## Lectura por USB
Configura Minicom a **57600, 8N1, sin control de flujo**. La placa usa un reloj de 27 MHz, PS/2 CLK=25, DATA=26, UART TX=17, RX=18 y reset activo en bajo por el pin 4. Al arrancar el firmware envía PS2 IRQ. Presionar y soltar Num8 produce 01 y 00 en líneas separadas. El Enter del pad produce 08 y luego 00.

## Verificación
El testbench del wrapper comprueba reset, IRQ de 30 ciclos, lectura registrada, dirección inválida, retención del dato sin selección y escritura ignorada. El testbench de SoC arranca el ELF convertido a HEX, estimula las líneas PS/2 y decodifica el pin TX. Verifica la secuencia 01, 00, 08, 00, las interrupciones aceptadas por el CPU y las lecturas en 0x00480010.

El firmware enlaza el driver desde libfemtorv.a. La ISR lee los ocho bits, descarta estados repetidos y encola hasta 15 cambios. El bucle principal imprime el estado en hexadecimal; OVF indica desbordamiento. Ambos registros MMIO son de lectura. DONE, en 0x00480014, refleja el pulso de hardware y su lectura no lo borra. El mapa del wrapper, el decodificador del SoC y los pines son los que ya utiliza el repositorio.

La síntesis conserva advertencias del diseño base por señales de lectura de periféricos aritméticos sin instancia y anchos de puertos del panel LED. La verificación cubrió el recorrido PS/2–CPU–UART. Falta la comprobación física en placa.
