module ipv4_parser (
    input  logic clk,
    input  logic reset_n,
    input  logic [7:0] data,
    input  logic valid,
    output logic ready,
    input  logic last,
    output logic result_valid,
    output logic malformed,
    output logic [7:0] protocol,
    output logic [31:0] src_ip, dst_ip,
    output logic [15:0] src_port, dst_port
);
    logic [7:0] header [0:32];
    logic [15:0] packet_length, total_length, transport_length, udp_length;
    logic [15:0] fragment;
    logic [7:0] tcp_header_length;
    logic checking;

    assign ready = !checking;
    assign total_length = {header[2], header[3]};
    assign fragment = {header[6], header[7]};
    assign transport_length = total_length - 16'd20;
    assign udp_length = {header[24], header[25]};
    assign tcp_header_length = {2'b00, header[32][7:4], 2'b00};

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            packet_length <= '0;
            checking <= 0;
            result_valid <= 0;
            malformed <= 0;
            protocol <= '0;
            src_ip <= '0;
            dst_ip <= '0;
            src_port <= '0;
            dst_port <= '0;
        end else begin
            result_valid <= checking;
            if (checking) begin
                malformed <= packet_length < 28 || packet_length > 1500 ||
                            header[0] != 8'h45 || total_length != packet_length ||
                            (fragment & 16'hbfff) != 0 ||
                            (header[9] != 6 && header[9] != 17) ||
                            (header[9] == 6 && (transport_length < 20 ||
                             tcp_header_length < 20 || {8'b0, tcp_header_length} > transport_length)) ||
                            (header[9] == 17 && udp_length != transport_length);
                protocol <= header[9];
                src_ip <= {header[12], header[13], header[14], header[15]};
                dst_ip <= {header[16], header[17], header[18], header[19]};
                src_port <= {header[20], header[21]};
                dst_port <= {header[22], header[23]};
                checking <= 0;
                packet_length <= 0;
            end else if (valid && ready) begin
                if (packet_length <= 32)
                    header[packet_length[5:0]] <= data;
                // Saturate so an oversized stream cannot wrap into a valid length.
                if (packet_length < 1501)
                    packet_length <= packet_length + 1'b1;
                checking <= last;
            end
        end
    end
endmodule
