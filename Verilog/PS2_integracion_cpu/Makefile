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
# Objetivos de SIMULACION:
#   make perip     -> prueba del envoltorio MMIO (perip_ps2_TB), sin CPU
#   make soc       -> integracion CPU+PS/2 (SOC_ps2_TB), guarda botones en RAM
#   make sim_leds  -> integracion CPU+PS/2+LEDs (SOC_ps2_leds_TB)
#   make wave_soc  -> abre el VCD de 'soc' en GTKWave
#   make wave_leds -> abre el VCD de 'sim_leds' en GTKWave
#
# Objetivos de FPGA (Tang Nano 9K, TOP = top_ps2_cpu_leds):
#   make synth     -> sintetiza y genera el bitstream .fs (yosys+nextpnr+gowin)
#   make load      -> carga a SRAM (volatil) con openFPGALoader
#   make flash     -> graba en la flash (persistente)
#
#   make clean     -> borra artefactos de simulacion, firmware y FPGA
#
# Nota: bram.v hace $readmemh("./firmware.hex"). Cada objetivo regenera el
# firmware.hex adecuado (ps2_test o ps2_leds) justo antes de usarlo.
#============================================================================

IVERILOG = iverilog -g2012
VVP      = vvp

# CPU y RAM: movidos a la carpeta padre (Verilog/). Se referencian por nombre
# y se pasan al simulador; no se modifican.
FEMTO    = ..
CPU      = $(FEMTO)/femtorv32_quark_V2.v
RAM      = $(FEMTO)/bram.v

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

CHECK_TOOLCHAIN = test -n "$(CROSS)" || { echo "ERROR: no se encontro toolchain RISC-V (gcc). Instala una o pasa CROSS=."; exit 1; }

# --- FPGA (Tang Nano 9K) ---
TOP      = top_ps2_cpu_leds
DEVICE   = GW1NR-LV9QN88PC6/I5
FAMILY   = GW1N-9C
CST      = tangnano9k.cst
# Fuentes RTL del TOP (CPU y RAM se referencian por nombre; aqui como fuentes).
FPGA_SRCS = $(TOP).v SOC_ps2_leds.v perip_ps2.v perip_leds.v $(CORE) $(CPU) $(RAM)

.PHONY: all perip soc sim_leds wave_perip wave_soc wave_leds \
        fw_test fw_leds synth load flash lst clean

all: perip soc sim_leds

#--------------------------- Simulacion ------------------------------------

# Prueba del periferico a nivel de bus (sin CPU).
perip: perip_ps2_TB.v $(PERIPH)
	$(IVERILOG) -o perip_ps2_tb.vpp perip_ps2_TB.v $(PERIPH)
	$(VVP) perip_ps2_tb.vpp

# Integracion CPU + PS/2 (guarda el estado de botones en RAM).
soc: SOC_ps2_TB.v SOC_ps2.v $(PERIPH) fw_test
	$(IVERILOG) -o soc_ps2_tb.vpp SOC_ps2_TB.v SOC_ps2.v $(PERIPH) $(CPU) $(RAM)
	$(VVP) soc_ps2_tb.vpp

# Integracion CPU + PS/2 + LEDs (la CPU calcula el patron y lo escribe).
sim_leds: SOC_ps2_leds_TB.v SOC_ps2_leds.v perip_ps2.v perip_leds.v $(CORE) fw_leds
	$(IVERILOG) -o soc_ps2_leds_tb.vpp SOC_ps2_leds_TB.v SOC_ps2_leds.v \
		perip_ps2.v perip_leds.v $(CORE) $(CPU) $(RAM)
	$(VVP) soc_ps2_leds_tb.vpp

#--------------------------- Firmware --------------------------------------
# Cada regla deja el firmware.hex adecuado (lo que lee bram.v).

# Firmware de la prueba CPU+PS/2 (ASM): lee botones y los guarda en RAM.
fw_test:
	@$(CHECK_TOOLCHAIN)
	$(CC) $(CFLAGS) -T firmware/bram.ld -o firmware/ps2_test.elf firmware/ps2_test.S
	$(OBJCOPY) -O binary firmware/ps2_test.elf firmware/ps2_test.bin
	od -An -tx4 -v firmware/ps2_test.bin | awk 'NF{for(i=1;i<=NF;i++)print $$i}' > firmware.hex
	@echo "firmware.hex (ps2_test) generado con $(CROSS)gcc"

# Firmware de la prueba CPU+PS/2+LEDs (C): lee botones -> calcula LEDs -> escribe.
fw_leds:
	@$(CHECK_TOOLCHAIN)
	$(CC) $(CFLAGS) -T firmware/bram_c.ld -o firmware/ps2_leds.elf firmware/start.S firmware/ps2_leds.c
	$(OBJCOPY) -O binary firmware/ps2_leds.elf firmware/ps2_leds.bin
	od -An -tx4 -v firmware/ps2_leds.bin | awk 'NF{for(i=1;i<=NF;i++)print $$i}' > firmware.hex
	@echo "firmware.hex (ps2_leds) generado con $(CROSS)gcc"

# Desensamblado del firmware de LEDs (depuracion).
lst: fw_leds
	$(OBJDUMP) -d firmware/ps2_leds.elf

#--------------------------- Sintesis Gowin (himbaechel) -------------------
# El firmware de LEDs debe existir: bram.v lo embebe con $readmemh.
synth: $(TOP).fs

$(TOP).fs: $(FPGA_SRCS) $(CST) fw_leds
	yosys -p "read_verilog $(FPGA_SRCS); synth_gowin -top $(TOP) -json $(TOP).json"
	nextpnr-himbaechel --json $(TOP).json --write $(TOP)_pnr.json \
		--device $(DEVICE) --freq 27 --vopt family=$(FAMILY) --vopt cst=$(CST)
	gowin_pack -d $(FAMILY) -o $(TOP).fs $(TOP)_pnr.json

load: $(TOP).fs
	openFPGALoader -b tangnano9k $(TOP).fs

flash: $(TOP).fs
	openFPGALoader -b tangnano9k -f $(TOP).fs

#--------------------------- GTKWave ---------------------------------------
wave_perip: perip
	gtkwave perip_ps2_TB.vcd &

wave_soc: soc
	gtkwave SOC_ps2_TB.vcd &

wave_leds: sim_leds
	gtkwave SOC_ps2_leds_TB.vcd &

#--------------------------- Limpieza --------------------------------------
clean:
	rm -f *.vpp *.vcd firmware.hex *.json *.fs abc.history
	rm -f firmware/*.elf firmware/*.bin
