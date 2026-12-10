# Capa de entrada (input.h) y programa de prueba. NO modifica archivos de los
# demas: compila usando sus fuentes (libfemtorv, ps2_start.S, ps2_linker.ld).
#
#   make test               pruebas en el PC (sin hardware)
#   make firmware           compila el programa de prueba para el SoC (BRAM de 4 KiB)
#   make placa              firmware + bitstream + carga a la Tang Nano 9K
#   make restaurar_placa    deja firmware.hex y build/ del SoC como estan en git
#   make clean

TP     := ../FemtoRV32_PS2/digital_UN/basic_circuits/test_peripherals
FW     := $(TP)/firmware
LIB    := $(FW)/c/libfemtorv
RTL    := $(TP)/rtl
BUILD  := build
CROSS  ?= riscv64-unknown-elf
CC     := $(CROSS)-gcc
AS     := $(CROSS)-as
LD     := $(CROSS)-ld
OBJDUMP:= $(CROSS)-objdump
SIZE   := $(CROSS)-size
FRAME_DELAY ?= 100000

CFLAGS := -std=c11 -Os -march=rv32i_zicsr -mabi=ilp32 -ffreestanding -fno-builtin -fno-pic -fno-pie \
          -fno-stack-protector -msmall-data-limit=0 -mno-relax -ffunction-sections -fdata-sections \
          -Wall -Wextra -Werror -Isrc -I$(LIB)/include

.PHONY: test firmware placa restaurar_placa clean

test:
	mkdir -p $(BUILD)
	gcc -std=c11 -Wall -Wextra -Werror -O1 -fsanitize=address,undefined -o $(BUILD)/test_input test/test_input.c src/input.c
	$(BUILD)/test_input

$(BUILD):
	mkdir -p $(BUILD)

firmware: | $(BUILD)
	$(CC) $(CFLAGS) -DFRAME_DELAY=$(FRAME_DELAY)u -c src/demo_input.c -o $(BUILD)/demo_input.o
	$(CC) $(CFLAGS) -c src/input.c   -o $(BUILD)/input.o
	$(CC) $(CFLAGS) -c $(LIB)/hwps2.c -o $(BUILD)/hwps2.o
	$(CC) $(CFLAGS) -c $(LIB)/print.c -o $(BUILD)/print.o
	$(AS) -march=rv32i -mabi=ilp32 -I$(LIB) -o $(BUILD)/uart.o $(LIB)/uart.S
	$(AS) -march=rv32i -mabi=ilp32 -o $(BUILD)/ps2_start.o $(FW)/c/ps2_start.S
	$(LD) -m elf32lriscv --no-relax --gc-sections --print-memory-usage -T $(FW)/c/ps2_linker.ld \
	      -Map $(BUILD)/demo.map -o $(BUILD)/demo.elf \
	      $(BUILD)/ps2_start.o $(BUILD)/demo_input.o $(BUILD)/input.o $(BUILD)/hwps2.o $(BUILD)/print.o $(BUILD)/uart.o
	$(OBJDUMP) -d $(BUILD)/demo.elf > $(BUILD)/demo.lst
	$(SIZE) $(BUILD)/demo.elf
	$(FW)/firmware_words_src/firmware_words $(BUILD)/demo.elf -ram 4096 -max_addr 4096 -out $(BUILD)/firmware.hex

# El SoC lee rtl/firmware.hex. build_tang_nano_9k_ps2 siempre recompila test_ps2.c
# con "$(MAKE) -C ../firmware/c ps2_firmware"; con MAKE=true esa linea no hace
# nada y se usa el firmware.hex de este programa.
placa: firmware
	cp $(BUILD)/firmware.hex $(RTL)/firmware.hex
	$(MAKE) -C $(RTL) build_tang_nano_9k_ps2 MAKE=true
	openFPGALoader --board tangnano9k --write-sram --bitstream $(RTL)/build/nano9k_ps2/soc_ps2_tang_nano_9k.fs
	@echo "Cargado. Al terminar: make restaurar_placa (no hagas commit de rtl/ en este estado)."

restaurar_placa:
	git checkout -- $(RTL)/firmware.hex $(RTL)/build/nano9k_ps2

clean:
	rm -rf $(BUILD)
