module uart_frame_echo #(
    parameter int CLOCK_HZ = 50_000_000,
    parameter int BAUD = 115_200,
    parameter int GAP_CYCLES = CLOCK_HZ / 100
) (
    input  logic clk,
    input  logic reset_n,
    input  logic rx,
    output logic tx
);
    localparam logic [7:0] MAGIC_FIRST = 8'hA5;
    localparam logic [7:0] MAGIC_SECOND = 8'h5A;
    localparam int MAX_PAYLOAD = 1500;
    localparam int HEADER_BYTES = 6;
    localparam int BUFFER_BYTES = HEADER_BYTES + MAX_PAYLOAD + 2;
    localparam int INDEX_WIDTH = $clog2(BUFFER_BYTES);
    localparam int GAP_WIDTH = (GAP_CYCLES > 1) ? $clog2(GAP_CYCLES) : 1;
    localparam logic [GAP_WIDTH-1:0] GAP_LAST = GAP_WIDTH'(GAP_CYCLES - 1);

    typedef enum logic [3:0] {
        SEEK, MAGIC, HEADER, PAYLOAD, CRC_HIGH, CRC_LOW,
        SEND_MAGIC_FIRST, SEND_MAGIC_SECOND, READ_BYTE, SEND_BYTE, DRAIN
    } state_t;
    state_t state;

    logic [7:0] bytes [0:BUFFER_BYTES-1];
    logic [INDEX_WIDTH-1:0] byte_index, last_index;
    logic [7:0] buffered_byte, length_high;
    logic [15:0] payload_left, crc;
    logic [GAP_WIDTH-1:0] gap;
    logic receiving, store_byte;
    logic [7:0] rx_data, tx_data;
    logic rx_valid, rx_error, tx_valid, tx_ready;

    function automatic logic [15:0] update_crc(
        input logic [15:0] current, input logic [7:0] value
    );
        logic [15:0] next_crc;
        next_crc = current ^ {value, 8'h00};
        for (int bit_index = 0; bit_index < 8; bit_index++)
            next_crc = (next_crc << 1) ^ (next_crc[15] ? 16'h1021 : 16'h0000);
        update_crc = next_crc;
    endfunction

    uart_rx #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) receiver (
        .clk(clk), .reset_n(reset_n), .rx(rx), .data(rx_data),
        .valid(rx_valid), .framing_error(rx_error)
    );
    uart_tx #(.CLOCK_HZ(CLOCK_HZ), .BAUD(BAUD)) transmitter (
        .clk(clk), .reset_n(reset_n), .data(tx_data), .valid(tx_valid),
        .ready(tx_ready), .tx(tx)
    );

    logic buffering;
    assign buffering = state == HEADER || state == PAYLOAD ||
                       state == CRC_HIGH || state == CRC_LOW;
    assign receiving = state == MAGIC || buffering;
    assign store_byte = rx_valid && buffering;
    assign tx_valid = state == SEND_MAGIC_FIRST || state == SEND_MAGIC_SECOND ||
                      state == SEND_BYTE;
    assign tx_data = state == SEND_MAGIC_FIRST  ? MAGIC_FIRST :
                     state == SEND_MAGIC_SECOND ? MAGIC_SECOND : buffered_byte;

    // Replay the validated frame from a synchronous memory read.
    always_ff @(posedge clk) begin
        if (store_byte)
            bytes[byte_index] <= rx_data;
        if (state == READ_BYTE)
            buffered_byte <= bytes[byte_index];
    end

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state <= SEEK;
            byte_index <= '0;
            last_index <= '0;
            length_high <= '0;
            payload_left <= '0;
            crc <= '1;
            gap <= '0;
        end else begin
            if (!receiving || rx_valid || rx_error)
                gap <= '0;
            else if (gap != GAP_LAST)
                gap <= gap + 1'b1;

            if (receiving && (rx_error || (!rx_valid && gap == GAP_LAST))) begin
                state <= SEEK;
            end else begin
                case (state)
                    SEEK: if (rx_valid && rx_data == MAGIC_FIRST)
                        state <= MAGIC;
                    MAGIC: if (rx_valid) begin
                        if (rx_data == MAGIC_SECOND) begin
                            byte_index <= '0;
                            crc <= '1;
                            state <= HEADER;
                        end else if (rx_data != MAGIC_FIRST) begin
                            state <= SEEK;
                        end
                    end
                    HEADER: if (rx_valid) begin
                        crc <= update_crc(crc, rx_data);
                        byte_index <= byte_index + 1'b1;
                        case (byte_index)
                            0, 1: if (rx_data != 8'h01)
                                state <= rx_data == MAGIC_FIRST ? MAGIC : SEEK;
                            4: length_high <= rx_data;
                            5: begin
                                payload_left <= {length_high, rx_data};
                                if ({length_high, rx_data} > 16'(MAX_PAYLOAD))
                                    state <= SEEK;
                                else if ({length_high, rx_data} == 0)
                                    state <= CRC_HIGH;
                                else
                                    state <= PAYLOAD;
                            end
                            default: ;
                        endcase
                    end
                    PAYLOAD: if (rx_valid) begin
                        crc <= update_crc(crc, rx_data);
                        byte_index <= byte_index + 1'b1;
                        payload_left <= payload_left - 1'b1;
                        if (payload_left == 1)
                            state <= CRC_HIGH;
                    end
                    CRC_HIGH: if (rx_valid) begin
                        byte_index <= byte_index + 1'b1;
                        state <= rx_data == crc[15:8] ? CRC_LOW : SEEK;
                    end
                    CRC_LOW: if (rx_valid) begin
                        last_index <= byte_index;
                        byte_index <= '0;
                        state <= rx_data == crc[7:0] ? SEND_MAGIC_FIRST : SEEK;
                    end
                    SEND_MAGIC_FIRST: if (tx_ready)
                        state <= SEND_MAGIC_SECOND;
                    SEND_MAGIC_SECOND: if (tx_ready)
                        state <= READ_BYTE;
                    READ_BYTE: state <= SEND_BYTE;
                    SEND_BYTE: if (tx_ready) begin
                        if (byte_index == last_index) begin
                            state <= DRAIN;
                        end else begin
                            byte_index <= byte_index + 1'b1;
                            state <= READ_BYTE;
                        end
                    end
                    DRAIN: if (tx_ready)
                        state <= SEEK;
                    default: state <= SEEK;
                endcase
            end
        end
    end
endmodule
