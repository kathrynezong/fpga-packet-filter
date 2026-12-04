module uart_rx #(
    parameter int CLOCK_HZ = 50_000_000,
    parameter int BAUD = 115_200
) (
    input  logic       clk,
    input  logic       reset_n,
    input  logic       rx,
    output logic [7:0] data,
    output logic       valid,
    output logic       framing_error
);
    localparam int BIT_CYCLES = (CLOCK_HZ + BAUD / 2) / BAUD;
    localparam int TIMER_WIDTH = $clog2(BIT_CYCLES);
    localparam logic [TIMER_WIDTH-1:0] FULL_BIT = TIMER_WIDTH'(BIT_CYCLES - 1);
    localparam logic [TIMER_WIDTH-1:0] HALF_BIT = TIMER_WIDTH'(BIT_CYCLES / 2 - 1);

    typedef enum logic [2:0] {IDLE, START_BIT, DATA_BITS, STOP_BIT, WAIT_HIGH} state_t;
    state_t state;
    logic rx_meta, rx_sync;
    logic [TIMER_WIDTH-1:0] timer;
    logic [2:0] bit_index;
    logic [7:0] received;

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= IDLE;
            timer <= '0;
            bit_index <= '0;
            received <= '0;
            data <= '0;
            valid <= 1'b0;
            framing_error <= 1'b0;
        end else begin
            valid <= 1'b0;
            framing_error <= 1'b0;
            if (state == IDLE) begin
                if (!rx_sync) begin
                    state <= START_BIT;
                    timer <= HALF_BIT;
                end
            end else if (state == WAIT_HIGH) begin
                if (rx_sync)
                    state <= IDLE;
            end else if (timer != 0) begin
                timer <= timer - 1'b1;
            end else begin
                timer <= FULL_BIT;
                case (state)
                    START_BIT: begin
                        state <= rx_sync ? IDLE : DATA_BITS;
                        bit_index <= '0;
                    end
                    DATA_BITS: begin
                        received[bit_index] <= rx_sync;
                        if (bit_index == 3'd7)
                            state <= STOP_BIT;
                        else
                            bit_index <= bit_index + 1'b1;
                    end
                    STOP_BIT: begin
                        state <= IDLE;
                        if (rx_sync) begin
                            data <= received;
                            valid <= 1'b1;
                        end else begin
                            state <= WAIT_HIGH;
                            framing_error <= 1'b1;
                        end
                    end
                    default: state <= IDLE;
                endcase
            end
        end
    end
endmodule
