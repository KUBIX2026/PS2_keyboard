TARGET = RX_PS2
OBJS   = controlRX_PS2.v datapathRX_PS2.v controlTIMEOUT_PS2.v datapathTIMEOUT_PS2.v TIMEOUT_PS2.v RX_PS2.v

.PHONY: sim sim_nowave wave synth sim_post_syn svg clean
sim:
	iverilog -g2012 -DBENCH -s $(TARGET)_TB -o a.out $(TARGET)_TB.v $(OBJS)
	vvp a.out

sim_nowave:
	iverilog -g2012 -DBENCH -s $(TARGET)_TB -o a.out $(TARGET)_TB.v $(OBJS)
	vvp a.out

wave:
	gtkwave $(TARGET)_TB.vcd

synth:
	yosys -p "read_verilog $(OBJS); synth_gowin -top $(TARGET); write_verilog -noattr $(TARGET)_synth.v"

sim_post_syn: synth
	iverilog -g2012 -s $(TARGET)_TB -o post.out $(TARGET)_TB.v $(TARGET)_synth.v $$(yosys-config --datdir)/gowin/cells_sim.v
	vvp post.out

svg:
	yosys -p "read_verilog $(OBJS); hierarchy -top $(TARGET); proc; opt; show -format svg -prefix $(TARGET) $(TARGET)"

clean:
	rm -f a.out post.out *.vcd $(TARGET)_synth.v $(TARGET).svg $(TARGET).dot
