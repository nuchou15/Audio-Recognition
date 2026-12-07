

module i2s_receiver #(
    parameter WORD_WIDTH = 32
)(
    input logic SCK, // serial clock
    input logic WS, // word select
    input logic SD, // serial data
    output logic [WORD_WIDTH - 1: 0] data_left,
    output logic [WORD_WIDTH - 1: 0] data_right
);
    logic [WORD_WIDTH - 1: 0] temp_reg;
    logic [WORD_WIDTH - 1: 0] left_reg;
    logic [WORD_WIDTH - 1: 0] right_reg;

    logic [5:0] counter;
    logic w_c; // word complete

    initial begin
        temp_reg = 32'd0;
        left_reg = 32'd0;
        right_reg = 32'd0;
        counter = '0;
        w_c = '0;
    end

    always_ff @(negedge SCK) begin

        if (counter < 6'd32) begin
            counter <= counter + 6'd1;
            w_c <= 1'b0;
        end
        else begin
            counter <= '0;
            w_c <= 1'b1;
        end


        temp_reg <= (temp_reg << 1) + SD;
    end

    always_comb begin
        if (w_c) begin
            if (WS) begin
                right_reg = temp_reg;
            end
            else begin
                left_reg = temp_reg;
            end
        end
    end

    assign data_right = right_reg;
    assign data_left = left_reg;
endmodule


