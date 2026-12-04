`timescale 1ns/1ps

module uart_echo_tb;
    localparam realtime BIT_TIME = 1.0e9 / 115_200;

    bit clk = 0;
    bit reset_n = 1;
    bit rx = 1;
    wire tx, framing_error, overflow;
    int framing_errors;

    always #10 clk = ~clk;

    uart_echo dut (
        .clk(clk), .reset_n(reset_n), .rx(rx), .tx(tx),
        .framing_error(framing_error), .overflow(overflow)
    );

    always @(posedge clk) begin
        if (framing_error)
            framing_errors++;
        if (overflow)
            $fatal(1, "Unexpected echo buffer overflow");
    end

    task automatic send_byte(input logic [7:0] data, input bit stop_bit);
        rx = 0;
        #(BIT_TIME);
        for (int i = 0; i < 8; i++) begin
            rx = data[i];
            #(BIT_TIME);
        end
        rx = stop_bit;
        #(BIT_TIME);
        rx = 1;
    endtask

    task automatic expect_byte(input logic [7:0] expected);
        logic [7:0] received;
        @(negedge tx);
        #(BIT_TIME / 2);
        if (tx !== 1'b0)
            $fatal(1, "Invalid echo start bit");
        for (int i = 0; i < 8; i++) begin
            #(BIT_TIME);
            received[i] = tx;
        end
        #(BIT_TIME);
        if (received !== expected || tx !== 1'b1)
            $fatal(1, "Expected %h, received %h with stop bit %b", expected, received, tx);
    endtask

    initial begin
        #1 reset_n = 0;
        #100 reset_n = 1;
        if (tx !== 1'b1)
            $fatal(1, "TX should idle high after reset");

        fork
            begin
                send_byte(8'h00, 1);
                send_byte(8'h55, 1);
                send_byte(8'hA3, 1);
                send_byte(8'hFF, 1);
            end
            begin
                expect_byte(8'h00);
                expect_byte(8'h55);
                expect_byte(8'hA3);
                expect_byte(8'hFF);
            end
        join

        fork
            begin
                rx = 0;
                #(BIT_TIME / 4);
                rx = 1;
                #(BIT_TIME);
                send_byte(8'h00, 0);
                #(BIT_TIME * 11);
            end
            begin
                @(negedge tx);
                $fatal(1, "Echoed a false start or a frame with an invalid stop bit");
            end
        join_any
        disable fork;

        if (framing_errors != 1)
            $fatal(1, "Expected one framing error, got %0d", framing_errors);

        fork
            send_byte(8'h81, 1);
            expect_byte(8'h81);
        join

        $display("PASS: UART echo, false start, framing error, and recovery");
        $finish;
    end

    initial begin
        #(BIT_TIME * 100);
        $fatal(1, "Timed out waiting for UART echo");
    end
endmodule
