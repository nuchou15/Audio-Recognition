`timescale 1ns/1ps
`include "uart.sv"

module tb_uart;

    localparam CLKS_PER_BIT = 26;
    localparam DATA_BITS = 8;

    logic clk = 1'b0;
    logic start = 1'b0;
    logic [DATA_BITS -1:0] data = 8'h50;
    logic tx_line;
    logic done;
    logic errors = 1'b0;

    uart #(
        .CLKS_PER_BIT(CLKS_PER_BIT),
        .DATA_BITS(DATA_BITS)
    ) tud (
        .clk(clk),
        .start(start),
        .data(data),
        .tx_line(tx_line),
        .done(done)
    );

    // 12 mhz clock for board
    always begin
        #41.6
        clk = ~clk;
    end

    task automatic uart_receive(
        input logic [DATA_BITS -1:0] sample
    );
        integer i;

        // wait for falling edge
        @(negedge tx_line);
        repeat(CLKS_PER_BIT/2) @(posedge clk);
        begin
            // receive 8 sample bits, LSB first
            for (i = 0; i < DATA_BITS; i = i+1) begin
                repeat (CLKS_PER_BIT) @(posedge clk);
                if (tx_line!== sample[i]) begin
                    $error("bit incorrect!");
                    errors = 1'b1;
                end
            end
        end
    endtask

    // ensure that start is a pulse and not stuck at one
    initial begin
        repeat (5) @(posedge clk);   // let things settle
        start <= 1'b1;               // raise it
        @(posedge clk);
        start <= 1'b0;               // drop it after one clock
    end

    initial begin
        // send left and right channel samples
        uart_receive(data);
        if (errors == 1'b0) $display("Test passed!");
        $finish;
    end

    initial begin
        #(CLKS_PER_BIT * 83.333 * 20);
        $error("Timeout");
        $finish;
    end

    initial begin
        $dumpfile("uart_tranmission.vcd");
        $dumpvars(0, tb_uart);
    end

endmodule
