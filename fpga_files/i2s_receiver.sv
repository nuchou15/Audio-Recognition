

module i2s_receiver #(
    parameter WORD_WIDTH = 24
)(
    input logic SCK, // serial clock
    input logic WS, // word select
    input logic SD, // serial data
    input logic reset_n, // ACTIVE LOW
    output logic [WORD_WIDTH - 1: 0] data_left,
    output logic [WORD_WIDTH - 1: 0] data_right,
    output logic data_valid
);
    logic [WORD_WIDTH - 1: 0] temp_reg;
    logic [WORD_WIDTH - 1: 0] left_reg;
    logic [WORD_WIDTH - 1: 0] right_reg;

    logic [$clog2(WORD_WIDTH + 1) -1 : 0] counter;
    logic w_c; // word complete

    logic previous_WS; // previous WS
    logic word_WS; // current channel indicator

    logic synchronized;
    logic capturing;

    initial begin
        temp_reg = '0;
        left_reg = '0;
        right_reg = '0;
        counter = '0;
        w_c = 1'b0;
        previous_WS = WS;
        word_WS = WS;
    end

    always_ff @(posedge SCK or negedge reset_n) begin
        if (!reset_n) begin
            temp_reg <= '0;
            counter <= '0;

            data_left <= '0;
            data_right <= '0;
            data_valid <= 1'b0;
            w_c <= 1'b0;

            previous_WS <= 1'b0;
            word_WS <= 1'b0;

            synchronized <= 1'b0;
            capturing <= 1'b0;
        end
        else begin

            // data_valid is a one-clock pulse
            data_valid <= 1'b0;

            // don't proceed until WS has been sampled at least once
            if (!synchronized) begin
                previous_WS <= WS;
                synchronized <= 1'b1;
            end

            // detect a change in WS, one time synchronization checkokay s
            else if (WS != previous_WS) begin
                previous_WS <= WS;
                word_WS <= WS;

                // restart bit counting to sychronize with transmitter
                // also the i2s one bit delay
                counter <= '0;
                temp_reg <= '0;
                capturing <= 1'b1;
            end
            else if (capturing) begin

                // collect the incoming data bits
                temp_reg <= (temp_reg << 1) | SD;

                // once a complete word has been received...
                if (counter == WORD_WIDTH - 1) begin

                    // rememeber to also consider the current bit
                    if (word_WS) right_reg <= (temp_reg << 1) | SD;
                    else left_reg <= (temp_reg << 1) | SD;

                    counter <= '0;
                    capturing <= 1'b0;
                    w_c <= 1'b1;
                    data_valid <= 1'b1;
                end
                else begin
                    counter <= counter + 1'b1;
                end
            end
        end
    end

    assign data_right = right_reg;
    assign data_left = left_reg;
endmodule


