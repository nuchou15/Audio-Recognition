`include "i2s_receiver.sv"
`timescale 1ns/1ps

module tb_i2s_receiver;

    localparam WORD_WIDTH = 24;

    logic SCK;
    logic WS;
    logic SD;
    logic reset_n;

    logic [WORD_WIDTH-1:0] data_left;
    logic [WORD_WIDTH-1:0] data_right;
    logic data_valid;

    i2s_receiver #(
        .WORD_WIDTH(WORD_WIDTH)
    ) dut (
        .SCK(SCK),
        .WS(WS),
        .SD(SD),
        .reset_n(reset_n),
        .data_left(data_left),
        .data_right(data_right),
        .data_valid(data_valid)
    );

    // clock 3.2 MHz for the microphone
    initial begin
        SCK = 1'b0;
        forever #166.5 SCK = ~SCK;
    end

    // send one complete I2S channel slot
    task automatic send_channel(
        input logic channel,
        input logic [WORD_WIDTH-1:0] sample
    );

        integer i;

        begin
            // change WS to indicate the new channel
            @(negedge SCK);
            WS = channel;

            // receiver detects the WS transition
            @(posedge SCK);
            #1;

            // send 24 sample bits, MSB first
            for (i = WORD_WIDTH-1; i >= 0; i = i-1) begin

                // data is transmitted on the NEGATIVE edge
                @(negedge SCK);
                SD = sample[i];

                @(posedge SCK);
                #1;

                // data_valid should pulse after the final bit
                if (i == 0) begin
                    if (data_valid !== 1'b1)
                        $error("data_valid was not asserted!");

                    if (channel == 1'b0 && data_left !== sample)
                        $error("Left sample incorrect!");

                    if (channel == 1'b1 && data_right !== sample)
                        $error("Right sample incorrect!");
                end
            end

            // send 7 padding clocks to complete the 32-bit slot
            repeat (7) begin
                @(negedge SCK);
                SD = 1'b0;

                @(posedge SCK);
                #1;

                if (data_valid !== 1'b0)
                    $error("data_valid should be low during padding!");
            end

            $display(
                "Channel %0d sample received: %h",
                channel,
                sample
            );
        end
    endtask

    // main test
    initial begin

        // initial signal values
        WS = 1'b1;
        SD = 1'b0;
        reset_n = 1'b1;

        // apply active-low reset
        #2 reset_n = 1'b0;

        repeat (3) @(posedge SCK);

        @(negedge SCK);
        reset_n = 1'b1;

        // allow receiver to synchronize with WS
        @(posedge SCK);

        // send left and right channel samples
        send_channel(1'b0, 24'hA1B2C3);
        send_channel(1'b1, 24'h5A6B7C);
        $display("All tests completed!");
        $finish;
    end

    initial begin
        $dumpfile("i2s_receiver.vcd");
        $dumpvars(0, tb_i2s_receiver);
    end

endmodule
