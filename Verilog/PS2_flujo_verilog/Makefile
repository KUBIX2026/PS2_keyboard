TOP    = PS2_FLUJO
RX_DIR = ../Recepcion_verilog
ID_DIR = ../IdentificarTrama_verilog
NES_DIR = ../salida_nes_verilog

SRCS = $(TOP).v controlPS2_FLUJO.v datapathPS2_FLUJO.v \
       $(RX_DIR)/RX_PS2.v $(RX_DIR)/controlRX_PS2.v $(RX_DIR)/datapathRX_PS2.v \
       $(ID_DIR)/ID_trama.v $(NES_DIR)/salida_nes.v

.PHONY: sim wave clean

sim:
	iverilog -g2012 -s $(TOP)_TB -o a.out $(TOP)_TB.v $(SRCS)
	vvp a.out

wave:
	gtkwave $(TOP)_TB.vcd &

clean:
	rm -f a.out $(TOP)_TB.vcd
