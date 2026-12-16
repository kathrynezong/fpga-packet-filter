module top #(
    parameter int unsigned TOGGLE_CYCLES = 25_000_000,
    parameter bit FRAMED_ECHO = 1'b1
) (
    input  logic       CLOCK_50,
    input  logic [0:0] KEY,
    output logic [0:0] LEDR,
    input  logic [0:0] GPIO_0,
    output logic [0:0] UART_TX
);
    localparam int COUNTER_WIDTH = (TOGGLE_CYCLES > 1) ? $clog2(TOGGLE_CYCLES) : 1;
    localparam logic [COUNTER_WIDTH-1:0] LAST_COUNT = COUNTER_WIDTH'(TOGGLE_CYCLES - 1);

    logic [1:0] reset_release;
    logic [COUNTER_WIDTH-1:0] count;

    generate
        if (FRAMED_ECHO) begin : framed_mode
            uart_frame_echo echo (
                .clk(CLOCK_50), .reset_n(reset_release[1]),
                .rx(GPIO_0[0]), .tx(UART_TX[0])
            );
        end else begin : byte_mode
            uart_echo echo (
                .clk(CLOCK_50), .reset_n(reset_release[1]),
                .rx(GPIO_0[0]), .tx(UART_TX[0]),
                .framing_error(), .overflow()
            );
        end
    endgenerate

    // Assert reset on button press and synchronize its release to CLOCK_50.
    always_ff @(posedge CLOCK_50 or negedge KEY[0]) begin
        if (!KEY[0])
            reset_release <= '0;
        else
            reset_release <= {reset_release[0], 1'b1};
    end

    always_ff @(posedge CLOCK_50 or negedge reset_release[1]) begin
        if (!reset_release[1]) begin
            count <= '0;
            LEDR[0] <= 1'b0;
        end else if (count == LAST_COUNT) begin
            count <= '0;
            LEDR[0] <= ~LEDR[0];
        end else begin
            count <= count + 1'b1;
        end
    end
endmodule
