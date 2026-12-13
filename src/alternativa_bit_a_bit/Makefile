# Receptor PS/2 bit a bit (trabajo de Santiago): simulacion y prueba en el SoC.
# NO modifica los archivos de los demas: usa el flujo, el identificador de
# trama y el periferico de cores/ps2/ tal como estan y solo reemplaza el RX.
#
#   make sim_rx            RX solo (AV=40)
#   make sim_flujo         flujo completo (PS2_FLUJO_TB de cores/ps2) con este RX
#   make sim_per           periferico (perip_ps2_TB de cores/ps2) con este RX
#   make sim_timeout       corte por bit en el flujo, AV=36
#   make sim_timeout_real  idem con tiempos reales, AV=2700
#   make test              todo lo anterior (sin GTKWave)
#   make wave_rx           abre GTKWave con el ultimo RX_PS2_TB
#   make usar_en_soc       copia este RX sobre cores/ps2/Recepcion_verilog (para la placa)
#   make restaurar_soc     devuelve esos archivos a como estan en git
#   make clean

ORIG   := ../FemtoRV32_PS2/digital_UN/basic_circuits/test_peripherals/rtl/cores/ps2
BUILD  := build
IVL    ?= iverilog
VVP    ?= vvp
GTKWAVE ?= gtkwave
FLAGS  := -g2012 -DBENCH -DSIM -DPASSTHROUGH_PLL -DBOARD_FREQ=27 -DCPU_FREQ=27

RX_SRC   := $(addprefix rtl/,RX_PS2.v controlRX_PS2.v datapathRX_PS2.v TIMEOUT_PS2.v controlTIMEOUT_PS2.v datapathTIMEOUT_PS2.v)
FLUJO_SRC:= $(addprefix $(ORIG)/PS2_flujo_verilog/,PS2_FLUJO.v controlPS2_FLUJO.v datapathPS2_FLUJO.v) $(ORIG)/IdentificarTrama_verilog/ID_trama.v
SOC_FILES:= RX_PS2.v controlRX_PS2.v datapathRX_PS2.v TIMEOUT_PS2.v controlTIMEOUT_PS2.v datapathTIMEOUT_PS2.v

.PHONY: sim_rx sim_flujo sim_per sim_timeout sim_timeout_real test wave_rx usar_en_soc restaurar_soc clean

$(BUILD):
	mkdir -p $(BUILD)

sim_rx: | $(BUILD)
	$(IVL) $(FLAGS) -s RX_PS2_TB -o $(BUILD)/rx.vvp tb/RX_PS2_TB.v $(RX_SRC)
	cd $(BUILD) && $(VVP) rx.vvp

sim_flujo: | $(BUILD)
	$(IVL) $(FLAGS) -s PS2_FLUJO_TB -o $(BUILD)/flujo.vvp $(ORIG)/PS2_flujo_verilog/PS2_FLUJO_TB.v $(FLUJO_SRC) $(RX_SRC)
	cd $(BUILD) && $(VVP) flujo.vvp

sim_per: | $(BUILD)
	$(IVL) $(FLAGS) -s perip_ps2_TB -o $(BUILD)/per.vvp $(ORIG)/perip_ps2_TB.v $(ORIG)/perip_ps2.v $(FLUJO_SRC) $(RX_SRC)
	cd $(BUILD) && $(VVP) per.vvp

sim_timeout: | $(BUILD)
	$(IVL) $(FLAGS) -s PS2_FLUJO_bit_TB -o $(BUILD)/timeout.vvp tb/PS2_FLUJO_bit_TB.v $(FLUJO_SRC) $(RX_SRC)
	cd $(BUILD) && $(VVP) timeout.vvp

sim_timeout_real: | $(BUILD)
	$(IVL) $(FLAGS) -s PS2_FLUJO_bit_TB \
	  -P PS2_FLUJO_bit_TB.AV=2700 -P PS2_FLUJO_bit_TB.P_FAST=1620 \
	  -o $(BUILD)/timeout_real.vvp tb/PS2_FLUJO_bit_TB.v $(FLUJO_SRC) $(RX_SRC)
	cd $(BUILD) && $(VVP) timeout_real.vvp

test: sim_rx sim_flujo sim_per sim_timeout sim_timeout_real

wave_rx:
	$(GTKWAVE) $(BUILD)/RX_PS2_TB.vcd &

# Para la placa: el SoC compila cores/ps2/Recepcion_verilog. Esto copia este RX
# encima (git lo mostrara como modificado). NO hagas commit en ese estado
# salvo que el equipo quiera adoptarlo; despues, make restaurar_soc.
usar_en_soc:
	for f in $(SOC_FILES); do cp rtl/$$f $(ORIG)/Recepcion_verilog/$$f; done
	@echo "RX bit a bit copiado a cores/ps2/Recepcion_verilog. Compila el SoC; luego: make restaurar_soc"

restaurar_soc:
	git checkout -- $(addprefix $(ORIG)/Recepcion_verilog/,$(SOC_FILES))
	@echo "cores/ps2/Recepcion_verilog restaurado a la version de git"

clean:
	rm -rf $(BUILD)
