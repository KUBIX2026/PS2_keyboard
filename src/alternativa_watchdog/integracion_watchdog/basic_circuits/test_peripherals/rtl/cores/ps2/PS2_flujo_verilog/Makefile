#============================================================================
# Makefile : PS2_FLUJO (recepcion PS/2 -> identificacion -> botones NES)
#
#   make sim   -> compila y simula PS2_FLUJO con su testbench (iverilog + vvp)
#   make wave  -> abre las ondas en gtkwave
#
# Este es el flujo DENTRO de la integracion del SoC (variante watchdog): el
# timeout es inline en datapathRX_PS2.v, por lo que NO hay modulos
# TIMEOUT_PS2 separados.
#
# La sintesis y carga a la placa del diseno completo se hacen desde el
# Makefile del SoC (rtl/), con 'make build_tang_nano_9k_ps2' /
# 'make configure_tang_nano_9k_ps2'. Aqui PS2_FLUJO no tiene wrapper de pines
# propio, asi que este Makefile solo cubre la simulacion del flujo aislado.
#
# Requiere la OSS CAD Suite:  source digital-logic-design activate
#============================================================================
TOP    = PS2_FLUJO

RX_DIR  = ../Recepcion_verilog
ID_DIR  = ../IdentificarTrama_verilog

# Fuentes del flujo PS/2 (watchdog inline, sin modulos TIMEOUT separados)
SRCS = $(TOP).v controlPS2_FLUJO.v datapathPS2_FLUJO.v \
       $(RX_DIR)/RX_PS2.v $(RX_DIR)/controlRX_PS2.v $(RX_DIR)/datapathRX_PS2.v \
       $(ID_DIR)/ID_trama.v

.PHONY: sim wave clean

#--------------------------- Simulacion ------------------------------------
sim:
	iverilog -g2012 -s $(TOP)_TB -o a.out $(TOP)_TB.v $(SRCS)
	vvp a.out

wave:
	gtkwave $(TOP)_TB.vcd &

clean:
	rm -f a.out *.vcd *.json *.fs
