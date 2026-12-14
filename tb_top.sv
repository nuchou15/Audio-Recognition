`timescale 1ns/1ps
`include "top.sv"

module tb_top;
    localparam CLKS_PER_BIT = 26;
    logic clk = 1'b0;
    logic mic_sd = 1'b0;
    wire sck;
    wire ws;
    wire tx_line;
    logic errors = 1'b0;
    logic [7:0] count = 8'd0;

    top tud (
        .clk(clk),
        ._8a(mic_sd),
        ._2a(sck),
        ._5a(ws),
        ._48b(tx_line)
    );
    
    initial begin
        #1 force tud.reset_n = 1'b1;
        #1 force tud.reset_n = 1'b0;
        #100 release tud.reset_n;
    end

    // 12 mhz clock for board
    always begin
        #41.6
        clk = ~clk;
    end

    // shift out one 24 bit word from the mic, MSB first
    task automatic send_word(
        input logic [23:0] word
    );
        integer i;

        for (i = 23; i >= 0; i = i - 1) begin
            mic_sd <= word[i];
            @(negedge sck);
        end
        mic_sd <= 1'b0;
    endtask

    // i2s: data starts one sck after ws changes, ws = 0 is the left channel
    // the sample is A5 (top byte), count (middle byte), 00 (bottom byte)
    always @(ws) begin
        @(posedge sck);
        @(negedge sck);
        if (ws == 1'b0) begin
            send_word({8'hA5, count, 8'h00});
            count = count + 1;
        end
    end

    task automatic uart_receive(
        output logic [7:0] sample
    );
        integer i;

        // wait for falling edge
        @(negedge tx_line);
        repeat(CLKS_PER_BIT/2) @(posedge clk);
        // receive 8 bits, LSB first
        for (i = 0; i < 8; i = i + 1) begin
            repeat (CLKS_PER_BIT) @(posedge clk);
            sample[i] = tx_line;
        end
    endtask

    logic [7:0] b0, b1, b2, previous;
    integer j;

    initial begin
        // first packet starts with AA 55 and sequence number 0
        uart_receive(b0);
        uart_receive(b1);
        uart_receive(b2);
        if (b0 !== 8'hAA || b1 !== 8'h55 || b2 !== 8'h00) begin
            $error("header incorrect. %h %h %h", b0, b1, b2);
            errors = 1'b1;
        end

        // first sample, middle byte is sent first and then the top byte
        uart_receive(b0);
        uart_receive(b1);
        previous = b0;
        if (b1 !== 8'hA5) begin
            $error("first sample incorrect. %h %h", b0, b1);
            errors = 1'b1;
        end

        // the next samples should count up by one
        for (j = 0; j < 10; j = j + 1) begin
            uart_receive(b0);
            uart_receive(b1);
            if (b1 !== 8'hA5 || b0 !== previous + 8'd1) begin
                $error("sample %0d incorrect! %h %h", j, b0, b1);
                errors = 1'b1;
            end
            previous = b0;
        end

        // top sets this if a sample came in before the last one was sent
        if (tud.overrun) begin
            $error("overrun!");
            errors = 1'b1;
        end

        if (errors == 1'b0) $display("Test passed!");
        $finish;
    end

    initial begin
        #3000000;
        $error("Timeout");
        $finish;
    end

    initial begin
        $dumpfile("top_transmission.vcd");
        $dumpvars(0, tb_top);
    end

endmodule