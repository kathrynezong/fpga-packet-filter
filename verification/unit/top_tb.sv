`timescale 1ns/1ps

module top_tb;
    localparam int TOGGLE_CYCLES = 4;

    bit clk = 0;
    logic [0:0] key = 1;
    wire [0:0] led;

    always #10 clk = ~clk;

    top #(.TOGGLE_CYCLES(TOGGLE_CYCLES)) dut (
        .CLOCK_50(clk),
        .KEY(key),
        .LEDR(led)
    );

    task automatic expect_led(input logic expected);
        #1;
        if (led[0] !== expected)
            $fatal(1, "At %0t: expected LEDR[0]=%b, got %b", $time, expected, led[0]);
    endtask

    task automatic expect_next_toggle(input logic previous);
        repeat (TOGGLE_CYCLES - 1) begin
            @(posedge clk);
            expect_led(previous);
        end
        @(posedge clk);
        expect_led(~previous);
    endtask

    task automatic release_reset;
        @(negedge clk);
        key[0] = 1;
        // The reset synchronizer takes two rising edges to release reset.
        repeat (2) begin
            @(posedge clk);
            expect_led(0);
        end
    endtask

    initial begin
        #2;
        key[0] = 0;
        expect_led(0);
        release_reset();

        expect_next_toggle(0);
        expect_next_toggle(1);
        expect_next_toggle(0);

        // Press reset between clock edges while the LED is on.
        key[0] = 0;
        expect_led(0);
        repeat (TOGGLE_CYCLES + 1) begin
            @(posedge clk);
            expect_led(0);
        end

        release_reset();
        expect_next_toggle(0);
        $display("PASS: LED toggle interval and reset behavior");
        $finish;
    end
endmodule
