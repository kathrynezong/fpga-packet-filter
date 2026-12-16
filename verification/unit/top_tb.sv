`timescale 1ns/1ps

module top_tb;
    localparam int TOGGLE_CYCLES = 4;
    localparam realtime UART_BIT_TIME = 1.0e9 / 115_200;
    localparam logic [7:0] ECHO_BYTE = 8'h41;

    bit clk = 0;
    logic [0:0] key = 1;
    wire [0:0] led;
    bit rx = 1;
    wire tx;

    always #10 clk = ~clk;

    top #(.TOGGLE_CYCLES(TOGGLE_CYCLES), .FRAMED_ECHO(1'b0)) dut (
        .CLOCK_50(clk),
        .KEY(key),
        .LEDR(led),
        .GPIO_0(rx),
        .UART_TX(tx)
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
        if (tx !== 1'b1)
            $fatal(1, "UART TX should idle high during reset");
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

        fork
            begin
                rx = 0;
                #(UART_BIT_TIME);
                for (int i = 0; i < 8; i++) begin
                    rx = ECHO_BYTE[i];
                    #(UART_BIT_TIME);
                end
                rx = 1;
                #(UART_BIT_TIME);
            end
            begin
                @(negedge tx);
                #(UART_BIT_TIME / 2);
                if (tx !== 1'b0)
                    $fatal(1, "Expected UART start bit");
                for (int i = 0; i < 8; i++) begin
                    #(UART_BIT_TIME);
                    if (tx !== ECHO_BYTE[i])
                        $fatal(1, "Incorrect UART echo at bit %0d", i);
                end
                #(UART_BIT_TIME);
                if (tx !== 1'b1)
                    $fatal(1, "Expected UART stop bit");
            end
        join
        $display("PASS: Board-level UART echo");
        $finish;
    end

    initial begin
        #(UART_BIT_TIME * 25);
        $fatal(1, "Timed out waiting for board-level UART echo");
    end
endmodule
