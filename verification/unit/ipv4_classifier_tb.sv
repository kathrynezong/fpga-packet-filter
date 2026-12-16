`timescale 1ns/1ps
module ipv4_classifier_tb;
    logic clk = 0;
    always #5 clk = ~clk;
    logic reset_n = 0;
    logic [7:0] data;
    logic valid = 0, last;
    logic ready;
    logic rule_write = 0;
    logic [2:0] rule_index;
    logic rule_enable, rule_pass;
    logic [103:0] rule_key, rule_mask;
    logic default_pass = 0;
    logic result_valid, malformed, pass, matched;
    logic [2:0] winning_rule;
    byte unsigned packet [0:1500];

    ipv4_classifier dut (.*);

    task automatic write_rule(input int slot, input bit enable, action,
                              input logic [103:0] key, mask);
        @(negedge clk);
        rule_write = 1;
        rule_index = 3'(slot);
        rule_enable = enable;
        rule_pass = action;
        rule_key = key;
        rule_mask = mask;
        @(negedge clk);
        rule_write = 0;
    endtask

    task automatic make_packet(input bit tcp);
        foreach (packet[i]) packet[i] = 0;
        packet[0] = 8'h45;
        packet[3] = tcp ? 40 : 28;
        packet[9] = tcp ? 6 : 17;
        {packet[12], packet[13], packet[14], packet[15]} = 32'hc0a80101;
        {packet[16], packet[17], packet[18], packet[19]} = 32'h0a000102;
        {packet[20], packet[21], packet[22], packet[23]} = 32'h12340035;
        packet[25] = 8;
        packet[32] = 8'h50;
    endtask

    task automatic check_packet(input int length, input bit invalid, accepted,
                                 input int winner);
        for (int i = 0; i < length; i++) begin
            @(negedge clk);
            if (i % 5 == 0) begin
                valid = 0;
                @(negedge clk);
            end
            if (!ready) $fatal(1, "Parser unexpectedly busy");
            valid = 1;
            data = packet[i];
            last = i == length - 1;
        end
        @(negedge clk);
        valid = 0;
        @(negedge clk);
        if (!result_valid || malformed !== invalid || pass !== accepted ||
            matched !== (winner >= 0) || (winner >= 0 && winning_rule != 3'(winner)))
            $fatal(1, "length %0d: expected malformed/pass/winner %b/%b/%0d, got %b/%b/%b/%0d",
                   length, invalid, accepted, winner, malformed, pass, matched, winning_rule);
        @(negedge clk);
        if (result_valid) $fatal(1, "Duplicate result");
    endtask

    task automatic check_reference_vectors;
        int file_handle, length, invalid, accepted, winner, count;
        default_pass = 0;
        write_rule(2, 1, 1, {8'd6, 80'b0, 16'd443}, {8'hff, 80'b0, 16'hffff});
        write_rule(4, 1, 0, {8'd17, 96'b0}, {8'hff, 96'b0});
        write_rule(7, 1, 1, 104'd53, 104'hffff);
        file_handle = $fopen("classifier_vectors.txt", "r");
        if (!file_handle) $fatal(1, "Missing classifier_vectors.txt");
        count = 0;
        while ($fscanf(file_handle, "%d %d %d %d", length, invalid, accepted, winner) == 4) begin
            for (int i = 0; i < length; i++)
                if ($fscanf(file_handle, "%h", packet[i]) != 1)
                    $fatal(1, "Incomplete reference vector %0d", count);
            check_packet(length, 1'(invalid), 1'(accepted), winner);
            count++;
        end
        $fclose(file_handle);
        if (count != 2000) $fatal(1, "Expected 2000 vectors, saw %0d", count);
        $display("PASS: %0d seeded Python reference vectors", count);
    endtask

    initial begin
        repeat (2) @(negedge clk);
        reset_n = 1;
        make_packet(0);
        check_packet(28, 0, 0, -1);
        write_rule(7, 1, 1, 104'h11c0a801010a00010212340035, '1);
        check_packet(28, 0, 1, 7);
        write_rule(2, 1, 0, 104'h00000000000000000000000035, 104'hffff);
        check_packet(28, 0, 0, 2);
        write_rule(2, 0, 0, '0, '0);
        check_packet(28, 0, 1, 7);
        default_pass = 1;
        packet[25] = 7;
        check_packet(28, 1, 0, -1);
        make_packet(0);
        packet[6] = 8'h20;
        check_packet(28, 1, 0, -1);
        make_packet(0);
        check_packet(27, 1, 0, -1);
        check_packet(1501, 1, 0, -1);
        make_packet(1);
        check_packet(40, 0, 1, -1);
        packet[32] = 8'h60;
        check_packet(40, 1, 0, -1);
        make_packet(1);
        check_packet(40, 0, 1, -1);
        check_reference_vectors();
        $display("PASS: IPv4 TCP/UDP classification, priority, malformed input, and recovery");
        $finish;
    end

    initial begin
        #5000000;
        $fatal(1, "Timed out");
    end
endmodule
