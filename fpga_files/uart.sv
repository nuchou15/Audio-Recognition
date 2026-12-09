
module uart #(
    parameter CLKS_PER_BIT = 104, // 12 MHz/115200 baud = 104
    parameter DATA_BITS = 8
) (
    input logic clk,
    input logic start,
    input logic [DATA_BITS - 1:0] data,
    output logic tx_line = 1'b1,
    output logic done = 1'b0
);

    // FSM state encoding
    localparam logic [2:0] IDLE = 3'd0;
    localparam logic [2:0] START = 3'd1;
    localparam logic [2:0] DATA = 3'd2;
    localparam logic [2:0] STOP = 3'd3;
    localparam logic [2:0] CLEANUP = 3'd4;

    logic [2:0] state = IDLE;
    logic [$clog2(CLKS_PER_BIT):0] clk_counter = 0;
    logic [$clog2(DATA_BITS):0] bit_idx = 0;
    logic [DATA_BITS -1 :0] buffer = 0;

    always_ff @(posedge clk) begin
        case (state)
            // hold the TX line high and wait for transmit req
            IDLE: begin
                tx_line <= 1'b1;
                done <= '0;
                clk_counter <= 0;
                bit_idx <= 0;

                if (start) begin
                    buffer <= data;
                    start <= START;
                end
            end

            // drive TX line low for one bit time to indicate start
            START: begin
                tx_line <= 1'b0;

                // meet baud rate
                if (clk_counter < CLKS_PER_BIT -1)
                    clk_counter <= clk_counter + 1;
                else begin
                    clk_counter <= 0;
                    state <= DATA;
                end
            end

            // shift out the data bits, one at a time, LSB first
            DATA: begin
                tx_line <= buffer[bit_idx];

                if (clk_counter < CLKS_PER_BIT - 1)
                    clk_counter <= clk_counter + 1;
                else begin
                    if (bit_idx < DATA_BITS - 1)
                        bit_idx <= bit_idx + 1;
                    else
                        bit_idx <= 0;
                        state <= STOP;
                end
            end

            // drive TX line high for one bit time to indicate stop
            STOP: begin
                tx_line <= 1'b1;

                if (clk_counter < CLKS_PER_BIT -1)
                    clk_counter <= clk_counter + 1;
                else begin
                    clk_counter <= 0;
                    state <= CLEANUP;
                end
            end

            // set done to true for one cycle and return to idle
            CLEANUP: begin
                done <= 1'b1;
                state <= IDLE;
            end

            default: state <= IDLE;
        endcase
    end

endmodule
