\`timescale 1ns / 1ps

module UART_rx_tb;

    reg clk;
    reg rst;
    reg rx;

    wire [7:0] rx_data;
    wire rx_done;
    wire framing_error;

    // Shorter bit period for simulation only.
    localparam CLKS_PER_BIT = 16;

    UART_rx #(.CLKS_PER_BIT(CLKS_PER_BIT)) uut (
        .clk(clk),
        .rst(rst),
        .rx(rx),
        .rx_data(rx_data),
        .rx_done(rx_done),
        .framing_error(framing_error)
    );

    // 25 MHz clock: 40 ns period.
    always #20 clk = ~clk;

    // Observe completion and framing-error notifications.
    always @(posedge clk) begin
        #1;
        if (rx_done)
            $display("BYTE RECEIVED = %h", rx_data);

        if (framing_error)
            $display("FRAMING ERROR!");
    end

    initial begin
        clk = 1'b0;
        rst = 1'b1;
        rx  = 1'b1; // UART idle level

        // Reset for five clock cycles.
        repeat (5) @(negedge clk);
        rst = 1'b0;

        // Leave the line idle briefly.
        repeat (2) @(negedge clk);

        // START bit (LOW)
        rx = 1'b0;
        repeat (CLKS_PER_BIT) @(negedge clk);

        // 8'h55 = 01010101, transmitted LSB first.
        rx = 1'b1; // D0
        repeat (CLKS_PER_BIT) @(negedge clk);

        rx = 1'b0; // D1
        repeat (CLKS_PER_BIT) @(negedge clk);

        rx = 1'b1; // D2
        repeat (CLKS_PER_BIT) @(negedge clk);

        rx = 1'b0; // D3
        repeat (CLKS_PER_BIT) @(negedge clk);

        rx = 1'b1; // D4
        repeat (CLKS_PER_BIT) @(negedge clk);

        rx = 1'b0; // D5
        repeat (CLKS_PER_BIT) @(negedge clk);

        rx = 1'b1; // D6
        repeat (CLKS_PER_BIT) @(negedge clk);

        rx = 1'b0; // D7
        repeat (CLKS_PER_BIT) @(negedge clk);

        // STOP bit (HIGH)
        rx = 1'b1;
        repeat (CLKS_PER_BIT) @(negedge clk);

        $display("-------------------------");
        $display("FINAL RX DATA = %h", rx_data);
        $display("FRAMING ERROR = %b", framing_error);
        $display("-------------------------");

        #100;
        $finish;
    end

endmodule
