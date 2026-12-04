module uart_tx #(
    parameter int CLOCK_HZ = 50_000_000,
    parameter int BAUD = 115_200
) (
    input  logic       clk,
    input  logic       reset_n,
    input  logic [7:0] data,
    input  logic       valid,
    output logic       ready,
    output logic       tx
);
    localparam int BIT_CYCLES = (CLOCK_HZ + BAUD / 2) / BAUD;
    localparam int TIMER_WIDTH = (BIT_CYCLES > 1) ? $clog2(BIT_CYCLES) : 1;
    localparam logic [TIMER_WIDTH-1:0] FULL_BIT = TIMER_WIDTH'(BIT_CYCLES - 1);

    logic [TIMER_WIDTH-1:0] timer;
    logic [3:0] bits_left;
    logic [9:0] frame;

    assign ready = (bits_left == 0);
    assign tx = frame[0];

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            timer <= '0;
            bits_left <= '0;
            frame <= '1;
        end else if (ready) begin
            if (valid) begin
                frame <= {1'b1, data, 1'b0};
                bits_left <= 4'd10;
                timer <= FULL_BIT;
            end
        end else if (timer == 0) begin
            frame <= {1'b1, frame[9:1]};
            bits_left <= bits_left - 1'b1;
            timer <= FULL_BIT;
        end else begin
            timer <= timer - 1'b1;
        end
    end
endmodule
