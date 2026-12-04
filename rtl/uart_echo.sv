module uart_echo #(
    parameter int CLOCK_HZ = 50_000_000,
    parameter int BAUD = 115_200
) (
    input  logic clk,
    input  logic reset_n,
    input  logic rx,
    output logic tx,
    output logic framing_error,
    output logic overflow
);
    logic [7:0] rx_data, pending_data;
    logic rx_valid, pending_valid, tx_ready;

    uart_rx #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) receiver (
        .clk(clk), .reset_n(reset_n), .rx(rx), .data(rx_data),
        .valid(rx_valid), .framing_error(framing_error)
    );

    uart_tx #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) transmitter (
        .clk(clk), .reset_n(reset_n), .data(pending_data),
        .valid(pending_valid), .ready(tx_ready), .tx(tx)
    );

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            pending_data <= '0;
            pending_valid <= 1'b0;
            overflow <= 1'b0;
        end else begin
            overflow <= 1'b0;
            if (tx_ready)
                pending_valid <= 1'b0;
            if (rx_valid) begin
                if (pending_valid && !tx_ready) begin
                    overflow <= 1'b1;
                end else begin
                    pending_data <= rx_data;
                    pending_valid <= 1'b1;
                end
            end
        end
    end
endmodule
