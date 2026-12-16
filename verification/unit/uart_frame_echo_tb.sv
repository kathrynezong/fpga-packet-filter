`timescale 1ns/1ps

module uart_frame_echo_tb;
    localparam realtime BIT_TIME = 1.0e9 / 115_200;
    bit clk = 0;
    bit key = 1;
    bit rx = 1;
    wire tx;
    typedef byte unsigned frame_t[];

    always #10 clk = ~clk;

    top dut (.CLOCK_50(clk), .KEY(key), .LEDR(), .GPIO_0(rx), .UART_TX(tx));

    task automatic send_byte(input byte value);
        rx = 0;
        #(BIT_TIME);
        for (int i = 0; i < 8; i++) begin
            rx = value[i];
            #(BIT_TIME);
        end
        rx = 1;
        #(BIT_TIME);
    endtask

    task automatic expect_byte(input byte value);
        logic [7:0] received;
        @(negedge tx);
        #(BIT_TIME / 2);
        if (tx !== 1'b0)
            $fatal(1, "Invalid response start bit");
        for (int i = 0; i < 8; i++) begin
            #(BIT_TIME);
            received[i] = tx;
        end
        #(BIT_TIME);
        if (tx !== 1'b1 || received !== value)
            $fatal(1, "Expected %h, got %h, stop bit %b", value, received, tx);
    endtask

    function automatic frame_t make_frame(input int sequence_id, input int length);
        frame_t frame;
        logic [15:0] checksum;
        logic feedback;
        frame = new[length + 10];
        frame[0] = 8'hA5;
        frame[1] = 8'h5A;
        frame[2] = 1;
        frame[3] = 1;
        frame[4] = sequence_id[15:8];
        frame[5] = sequence_id[7:0];
        frame[6] = length[15:8];
        frame[7] = length[7:0];
        for (int i = 0; i < length; i++)
            frame[8+i] = 8'(i + 165);
        checksum = 16'hFFFF;
        for (int i = 2; i < frame.size() - 2; i++) begin
            for (int b = 7; b >= 0; b--) begin
                feedback = checksum[15] ^ frame[i][b];
                checksum = checksum << 1;
                if (feedback)
                    checksum ^= 16'h1021;
            end
        end
        frame[length+8] = checksum[15:8];
        frame[length+9] = checksum[7:0];
        return frame;
    endfunction

    task automatic expect_echo(input byte unsigned frame[]);
        fork
            foreach (frame[i])
                send_byte(frame[i]);
            foreach (frame[i])
                expect_byte(frame[i]);
        join
        #(BIT_TIME);
    endtask

    task automatic expect_silence(input byte unsigned frame[], input realtime idle_time);
        fork
            begin
                foreach (frame[i])
                    send_byte(frame[i]);
                #(idle_time);
            end
            begin
                @(negedge tx);
                $fatal(1, "Invalid request received a reply");
            end
        join_any
        disable fork;
    endtask

    initial begin
        byte unsigned frame[];
        #1 key = 0;
        #100 key = 1;
        #100;

        expect_echo(make_frame(16'h1234, 4));
        frame = make_frame(2, 3);
        frame[frame.size()-1] ^= 1;
        expect_silence(frame, BIT_TIME * 20);
        expect_echo(make_frame(3, 0));

        frame = make_frame(4, 0);
        frame[6] = 8'h05;
        frame[7] = 8'hDD; // 1501
        expect_silence(frame, BIT_TIME * 20);
        expect_echo(make_frame(5, 2));

        frame = new[3];
        frame[0] = 8'hA5;
        frame[1] = 8'h5A;
        frame[2] = 8'h01;
        expect_silence(frame, 10_100_000);
        expect_echo(make_frame(6, 1500));
        $display("PASS: framed echo, length bounds, CRC rejection, and timeout recovery");
        $finish;
    end

    initial begin
        #300_000_000;
        $fatal(1, "Timed out waiting for a framed response");
    end
endmodule
