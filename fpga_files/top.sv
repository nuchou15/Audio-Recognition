module top (
    input  logic       clk,
    input  logic       mic_sd, // 12 MHz oscillator
    output logic       mic_sck,
    output logic       mic_ws,
    output logic       tx
);
    // ---------------- power-on reset ----------------
    logic [3:0] por_cnt = 4'd0;        // initialized by the FPGA bitstream
    logic       reset_n;
    always_ff @(posedge clk)
        if (!(&por_cnt))
            por_cnt <= por_cnt + 4'd1;

    assign reset_n = &por_cnt;

    // generate SCK and WS
    logic SCK;
    logic WS;
    i2s_clkgen #(.HALF_DIV(2)) clkgen (
        .clk(clk),
        .reset_n(reset_n),
        .SCK(SCK),
        .WS(WS));

    assign mic_sck = SCK;
    assign mic_ws  = WS;

    // apply generated SCK and WS to i2s receiver
    logic [23:0] data_left;
    logic [23:0] data_right;
    logic data_valid;

    i2s_receiver #(.WORD_WIDTH(24)) i2s_rx (
        .SCK(SCK),
        .WS(WS),
        .SD(mic_sd),
        .reset_n(reset_n),
        .data_left(data_left),
        .data_right(data_right),
        .data_valid(data_valid));

    // cross from SCK domain to clk domain
    logic [2:0] valid_sync = 3'b000;

    always_ff @(posedge clk)
        // 3-bit shift register
        valid_sync <= {valid_sync[1:0], data_valid};

    logic valid_rise;

    // 2-flop synchronizer
    // if valid_sync[1] is 1 but was JUST 0 (valid_sync[2]), then
    // it's a rising edge
    assign valid_rise = valid_sync[1] & ~valid_sync[2];

    // uart likes 8 bits of data, so send 3 bytes, LSB first
    logic [23:0] sample = 24'd0;
    logic [1:0] byte_idx = 2'd0;
    logic sending = 1'b0;
    logic uart_start = 1'b0;
    logic [7:0] uart_data;
    logic uart_done;

    always_comb begin
        case (byte_idx)
            2'd0: uart_data = sample[7:0];
            2'd1: uart_data = sample[15:8];
            default: uart_data = sample[23:16];
        endcase
    end

    always_ff @(posedge clk) begin
        uart_start <= 1'b0;

        if (!sending) begin

            // idle
            if (valid_rise) begin
                sample <= data_left;
                byte_idx <= 2'd0;
                sending <= 1'b1;
                uart_start <= 1'b1;
            end
        end

        else if (uart_done) begin
            // uart_done means one BYTE complete
            if (byte_idx == 2'd2)
                sending <= 1'b0;
            else begin
                byte_idx <= byte_idx + 2'd1;
                uart_start <= 1'b1;
            end
        end
    end


    uart #(.CLKS_PER_BIT(104), .DATA_BITS(8)) uart_tx (
        .clk(clk),
        .start(uart_start),
        .data(uart_data),
        .tx_line(tx),
        .done(uart_done)
    );

endmodule
