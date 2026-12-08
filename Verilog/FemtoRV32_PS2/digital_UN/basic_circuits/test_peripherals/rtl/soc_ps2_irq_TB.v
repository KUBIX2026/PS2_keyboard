// Arranque real desde firmware.hex; estimulo PS/2 y captura en el pin TXD.
`timescale 1ns/1ps
module soc_ps2_irq_TB;
    reg clk = 0, rst_n = 0, ps2_clk = 1, ps2_dat = 1;
    wire tx;
    soc_ps2_tang_nano_9k dut(.clk27(clk), .rst_n(rst_n), .ps2_clk(ps2_clk),
                             .ps2_dat(ps2_dat), .RXD(1'b1), .TXD(tx));
    always #18.519 clk = ~clk;

    task send_byte(input [7:0] value);
        reg [10:0] frame;
        integer i;
        begin
            frame = {1'b1, ~^value, value, 1'b0};
            for (i=0; i<11; i=i+1) begin
                ps2_dat = frame[i];
                repeat (675) @(negedge clk);
                ps2_clk = 0;
                repeat (1350) @(negedge clk);
                ps2_clk = 1;
                repeat (675) @(negedge clk);
            end
            ps2_dat = 1;
        end
    endtask

    // Receptor independiente: muestrea a 115 200, 8N1, desde el pin externo.
    task expect_char(input [7:0] expected);
        reg [7:0] value;
        integer b;
        begin
            @(negedge tx);
            repeat (352) @(negedge clk);
            for (b=0; b<8; b=b+1) begin
                value[b] = tx;
                repeat (234) @(negedge clk);
            end
            if (value !== expected || tx !== 1)
                $fatal(1,"UART: esperado %h, recibido %h, stop=%b",expected,value,tx);
        end
    endtask

    task expect_line(input string line);
        begin
            for (integer i=0; i<line.len(); i=i+1) expect_char(line[i]); expect_char(13); expect_char(10);
        end
    endtask

    integer bus_reads = 0, traps = 0;
    always @(posedge clk) begin
        if (dut.soc_0.CPU.interrupt_accepted) traps = traps + 1;
        if (dut.soc_0.mem_rstrb && dut.soc_0.mem_addr == 32'h00430010) begin
            if (dut.soc_0.cs !== 10'b0000010000) $fatal(1,"Chip-select PS2");
            bus_reads = bus_reads + 1;
        end
    end

    initial begin
        repeat (12) @(negedge clk);
        rst_n = 1;
        expect_char("P"); expect_char("S"); expect_char("2"); expect_char(" ");
        expect_char("I"); expect_char("R"); expect_char("Q"); expect_char(13); expect_char(10);
        fork
            begin
                send_byte(8'h75); // Num8 -> A
                send_byte(8'hF0); send_byte(8'h75);
                send_byte(8'hE0); send_byte(8'h5A); // Enter extendido
                send_byte(8'hE0); send_byte(8'hF0); send_byte(8'h5A);
            end
            begin
                expect_line("Tecla A presionada"); expect_line("Tecla A soltada");
                expect_line("Tecla Start presionada"); expect_line("Tecla Start soltada");
            end
        join
        if (traps < 4 || bus_reads < 4) $fatal(1,"Faltan IRQ o lecturas MMIO");
        $display("PASS SoC: arranque, IRQ, MMIO y TXD con nombres de botones");
        $finish;
    end
    initial begin repeat (650000) @(posedge clk); $fatal(1,"Timeout del SoC"); end
endmodule
