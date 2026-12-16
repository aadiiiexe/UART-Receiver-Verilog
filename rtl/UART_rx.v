\`timescale 1ns / 1ps

// UART Receiver: 8N1, LSB first
// Default configuration: 25 MHz clock, 9600 baud (CLKS_PER_BIT = 2604)
module UART_rx #(parameter CLKS_PER_BIT = 2604)(
    input  wire       rx,
    input  wire       clk,
    input  wire       rst,
    output reg  [7:0] rx_data,
    output reg        rx_done,
    output reg        framing_error
);

    // Synchronizer
    reg rx_meta;
    reg rx_sync;

    // Falling-edge detection
    reg  rx_sync_d;
    wire start_edge;

    // FSM state declarations
    localparam IDLE  = 2'b00,
               START = 2'b01,
               DATA  = 2'b10,
               STOP  = 2'b11;

    reg [1:0] state;
    reg [1:0] next_state;

    // Counters and receive register
    reg [11:0] baud_counter;
    reg [2:0]  bit_counter;
    reg [7:0]  rx_shift_reg;

    // Two-flip-flop input synchronizer
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end
        else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    // Remember the previous synchronized input value
    always @(posedge clk or posedge rst) begin
        if (rst)
            rx_sync_d <= 1'b1;
        else
            rx_sync_d <= rx_sync;
    end

    // Detect HIGH-to-LOW transition (start bit edge)
    assign start_edge = rx_sync_d & ~rx_sync;

    // Current-state register
    always @(posedge clk or posedge rst) begin
        if (rst)
            state <= IDLE;
        else
            state <= next_state;
    end

    // Next-state logic
    always @(*) begin
        next_state = state;

        case (state)
            IDLE: begin
                if (start_edge)
                    next_state = START;
                else
                    next_state = IDLE;
            end

            START: begin
                if (baud_counter == (CLKS_PER_BIT/2)-1) begin
                    if (rx_sync == 1'b0)
                        next_state = DATA;
                    else
                        next_state = IDLE;
                end
            end

            DATA: begin
                if ((baud_counter == CLKS_PER_BIT-1) && (bit_counter == 3'd7))
                    next_state = STOP;
                else
                    next_state = DATA;
            end

            STOP: begin
                if (baud_counter == CLKS_PER_BIT-1)
                    next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

    // Baud-rate counter: half-bit interval in START,
    // full-bit interval in DATA and STOP.
    always @(posedge clk or posedge rst) begin
        if (rst)
            baud_counter <= 12'd0;
        else if (state == IDLE)
            baud_counter <= 12'd0;
        else if (((state == START) && (baud_counter == (CLKS_PER_BIT/2)-1)) ||
                 (((state == DATA) || (state == STOP)) && (baud_counter == CLKS_PER_BIT-1)))
            baud_counter <= 12'd0;
        else
            baud_counter <= baud_counter + 1'b1;
    end

    // Data-bit position counter (D0 through D7)
    always @(posedge clk or posedge rst) begin
        if (rst)
            bit_counter <= 3'd0;
        else if (state == IDLE)
            bit_counter <= 3'd0;
        else if ((state == DATA) && (baud_counter == CLKS_PER_BIT-1))
            bit_counter <= bit_counter + 1'b1;
    end

    // Store each sampled serial bit in its correct bit position
    always @(posedge clk or posedge rst) begin
        if (rst)
            rx_shift_reg <= 8'b0;
        else if ((state == DATA) && (baud_counter == CLKS_PER_BIT-1))
            rx_shift_reg[bit_counter] <= rx_sync;
    end

    // Publish received byte only after a valid stop bit
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rx_data       <= 8'b0;
            rx_done       <= 1'b0;
            framing_error <= 1'b0;
        end
        else begin
            rx_done       <= 1'b0;
            framing_error <= 1'b0;

            if ((state == STOP) && (baud_counter == CLKS_PER_BIT-1)) begin
                if (rx_sync == 1'b1) begin
                    rx_data <= rx_shift_reg;
                    rx_done <= 1'b1;
                end
                else begin
                    framing_error <= 1'b1;
                end
            end
        end
    end

endmodule
