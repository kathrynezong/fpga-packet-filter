module ipv4_classifier (
    input  logic clk, reset_n,
    input  logic [7:0] data,
    input  logic valid, last,
    output logic ready,
    // Write configuration between packets. Key is protocol, IPs, then ports.
    input  logic rule_write,
    input  logic [2:0] rule_index,
    input  logic rule_enable, rule_pass,
    input  logic [103:0] rule_key, rule_mask,
    input  logic default_pass,
    output logic result_valid, malformed, pass, matched,
    output logic [2:0] winning_rule
);
    logic [7:0] protocol;
    logic [31:0] src_ip, dst_ip;
    logic [15:0] src_port, dst_port;
    logic [103:0] key;
    logic [7:0] enabled, actions;
    logic [103:0] keys [0:7], masks [0:7];

    ipv4_parser parser (
        .clk(clk), .reset_n(reset_n), .data(data), .valid(valid), .ready(ready),
        .last(last), .result_valid(result_valid), .malformed(malformed),
        .protocol(protocol), .src_ip(src_ip), .dst_ip(dst_ip),
        .src_port(src_port), .dst_port(dst_port)
    );
    assign key = {protocol, src_ip, dst_ip, src_port, dst_port};

    always_ff @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            enabled <= '0;
            actions <= '0;
        end else if (rule_write) begin
            enabled[rule_index] <= rule_enable;
            actions[rule_index] <= rule_pass;
        end
    end

    always_ff @(posedge clk) begin
        if (rule_write) begin
            keys[rule_index] <= rule_key;
            masks[rule_index] <= rule_mask;
        end
    end

    always_comb begin
        matched = 0;
        winning_rule = 0;
        pass = 0;
        if (result_valid && !malformed) begin
            pass = default_pass;
            for (int i = 7; i >= 0; i--) begin
                if (enabled[i] && ((key ^ keys[i]) & masks[i]) == 0) begin
                    matched = 1;
                    winning_rule = 3'(i);
                    pass = actions[i];
                end
            end
        end
    end
endmodule
