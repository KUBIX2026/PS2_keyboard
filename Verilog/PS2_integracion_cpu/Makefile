#============================================================================
# Makefile de la integracion CPU femtoRV32 + teclado PS/2.
#
# Simula con Icarus Verilog (iverilog + vvp). La CPU y la RAM se toman de
# femtoRV/ como fuentes de SOLO LECTURA (no se modifican); el resto vive en
# esta carpeta.
#
# El firmware se compila con la toolchain RISC-V (gcc + binutils). El prefijo
# se autodetecta; si usas otro, pasalo en la linea de make, por ejemplo:
#     make soc CROSS=riscv64-unknown-elf-
#
# Objetivos:
#   make perip     -> prueba del envoltorio MMIO (perip_ps2_TB), sin CPU
#   make soc       -> prueba de integracion completa con la CPU (SOC_ps2_TB)
#   make firmware  -> compila firmware/ps2_test.S -> firmware.hex
#   make wave_soc  -> abre el VCD del SOC en GTKWave
#   make clean     -> borra artefactos de simulacion y del firmware
#============================================================================

IVERILOG = iverilog -g2012
VVP      = vvp

FEMTO    = ../femtoRV/basic/rtl
CPU      = $(FEMTO)/cores/cpu/femtorv32_quark_V2.v
RAM      = $(FEMTO)/cores/bram/bram.v

CORE     = $(wildcard ps2_core/*.v)
PERIPH   = perip_ps2.v $(CORE)

# --- Toolchain RISC-V: autodeteccion del prefijo ---------------------------
# Toma el primer prefijo disponible de la lista. Se puede forzar con CROSS=.
CROSS ?= $(firstword $(foreach p,riscv64-elf- riscv64-unknown-elf- \
             riscv32-unknown-elf- riscv-none-elf- riscv64-linux-gnu-, \
             $(if $(shell command -v $(p)gcc 2>/dev/null),$(p))))
CC      = $(CROSS)gcc
OBJCOPY = $(CROSS)objcopy
OBJDUMP = $(CROSS)objdump
CFLAGS  = -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles -ffreestanding -Os
LDSCRIPT = firmware/bram.ld

.PHONY: all perip soc firmware wave_perip wave_soc clean

all: perip soc

# --- Prueba del periferico a nivel de bus (sin CPU) ---
perip: perip_ps2_TB.v $(PERIPH)
	$(IVERILOG) -o perip_ps2_tb.vpp perip_ps2_TB.v $(PERIPH)
	$(VVP) perip_ps2_tb.vpp

# --- Prueba de integracion con la CPU real ---
soc: SOC_ps2_TB.v SOC_ps2.v $(PERIPH) firmware
	$(IVERILOG) -o soc_ps2_tb.vpp SOC_ps2_TB.v SOC_ps2.v $(PERIPH) $(CPU) $(RAM)
	$(VVP) soc_ps2_tb.vpp

# --- Firmware: ps2_test.S -> ELF -> binario -> firmware.hex ($readmemh) ----
firmware: firmware.hex
firmware.hex: firmware/ps2_test.S $(LDSCRIPT)
	@test -n "$(CROSS)" || { echo "ERROR: no se encontro toolchain RISC-V (gcc). Instala una o pasa CROSS=."; exit 1; }
	$(CC) $(CFLAGS) -T $(LDSCRIPT) -o firmware/ps2_test.elf firmware/ps2_test.S
	$(OBJCOPY) -O binary firmware/ps2_test.elf firmware/ps2_test.bin
	od -An -tx4 -v firmware/ps2_test.bin | awk 'NF{for(i=1;i<=NF;i++)print $$i}' > firmware.hex
	@echo "firmware.hex generado con $(CROSS)gcc"

# Desensamblado util para depurar el firmware.
lst: firmware/ps2_test.elf
	$(OBJDUMP) -d firmware/ps2_test.elf

wave_perip: perip
	gtkwave perip_ps2_TB.vcd &

wave_soc: soc
	gtkwave SOC_ps2_TB.vcd &

clean:
	rm -f *.vpp *.vcd firmware.hex
	rm -f firmware/ps2_test.elf firmware/ps2_test.bin
