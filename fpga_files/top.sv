`include "i2s_receiver.sv"
`include "uart.sv"
`include "i2s_clk.sv"

module top (
    input  logic       clk, // 12 MHz oscillator
    input wire       _8a, // mic_sd
    output wire       _2a, // mic_sck
    output wire        _5a, // mic_ws
    output wire        _48b // tx
);
    // hold reset for 15 clock cycles
    logic [3:0] por_cnt = 4'd0;        // initialized by the FPGA bitstream
    logic       reset_n;
    always_ff @(posedge clk)
        if (!(&por_cnt))
            por_cnt <= por_cnt + 4'd1;

    assign reset_n = &por_cnt; // reduction and, only true when 1111

    // generate SCK and WS
    logic SCK;
    logic WS;
    i2s_clk #(.HALF_DIV(6)) clkgen (
        .clk(clk),
        .reset_n(reset_n),
        .SCK(SCK),
        .WS(WS));

    assign _2a = SCK;
    assign _5a  = WS;

    // apply generated SCK and WS to i2s receiver
    logic [23:0] data_left;
    logic [23:0] data_right;
    logic data_valid;

    i2s_receiver #(.WORD_WIDTH(24)) i2s_rx (
        .SCK(SCK),
        .WS(WS),
        .SD(_8a),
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

    // uart likes 8 bits of data, so send 2 bytes, LSB first
    // framing for packet to be sent to python model through serial

    localparam int BLOCK = 512;
    
    localparam logic [2:0] IDLE = 3'd0;
    localparam logic [2:0] H0 = 3'd1;
    localparam logic [2:0] H1 = 3'd2;
    localparam logic [2:0] SEQ = 3'd3;
    localparam logic [2:0] B0 = 3'd4;
    localparam logic [2:0] B1 = 3'd5;

    logic [2:0] tx_state = IDLE;
    logic [23:0] pending = 24'd0;
    logic pending_valid = 1'b0;
    logic [23:0] cur = 24'd0;
    logic [8:0] n_samp = 9'd0;
    logic [7:0] seq = 8'd0;
    logic overrun = 1'b0;

    logic uart_start = 1'b0;
    logic [7:0] uart_data;
    logic uart_done;

    always_comb begin
        case (tx_state)
            H0: uart_data = 8'hAA;
            H1: uart_data = 8'h55;
            SEQ: uart_data = seq;
            B0: uart_data = cur[15:8];
            default: uart_data = cur[23:16];
        endcase
    end

    always_ff @(posedge clk) begin
        uart_start <= 1'b0;

        case (tx_state)
            IDLE: if (pending_valid) begin
                cur <= pending;
                pending_valid <= 1'b0;
                uart_start <= 1'b1;
                tx_state <= (n_samp == 0) ? H0 : B0;
            end

            H0: if (uart_done) begin
                tx_state <= H1;
                uart_start <= 1'b1;
            end

            H1: if (uart_done) begin
                tx_state <= SEQ;
                uart_start <= 1'b1;
            end

            SEQ: if (uart_done) begin
                tx_state <= B0;
                uart_start <= 1'b1;
                seq <= seq + 8'd1;
            end

            B0: if (uart_done) begin
                tx_state <= B1;
                uart_start <= 1'b1;
            end

            B1: if (uart_done) begin
                tx_state <= IDLE;
                n_samp <= (n_samp == BLOCK - 1) ? 9'd0 : n_samp + 9'd1;
            end

            default: tx_state <= IDLE;
        endcase

        if (valid_rise) begin
            pending <= data_left;
            pending_valid <= 1'b1;
            if (pending_valid)
                overrun <= 1'b1;
        end
    end


    uart #(.CLKS_PER_BIT(26), .DATA_BITS(8)) uart_tx (
        .clk(clk),
        .start(uart_start),
        .data(uart_data),
        .tx_line(_48b),
        .done(uart_done)
    );

endmodule
