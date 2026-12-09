module i2s_clk #(
    parameter HALF_DIV = 2 // half of SCK's period, (12 MHz/2)/2 = 3 MHz
)(
    input logic clk,
    input logic reset_n,
    output logic SCK,
    output logic WS
);

    logic [$clog2(HALF_DIV)-1 : 0] div;
    logic [5:0] counter;
    logic [5:0] counter_next;

    assign counter_next = counter + 6'd1;

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            div <= '0;
            SCK <= 1'b0;
            counter <= '0;
            WS <= 1'b0;
        end
        else if (div == HALF_DIV -1) begin
            div <= '0;
            SCK <= ~SCK;

            // still holding old value, which means if SCK
            // is true, then it's about to be the falling edge
            // indicate transmission on falling edge
            if (SCK) begin
                counter <= counter_next;

                // WS is only 1 when counter is > 32, and < 64
                WS <= counter_next[5]; // sends the MSB of the counter (0 or 1 of bit 5)
            end
        end
        else div <= div + 1'b1;
    end
endmodule
