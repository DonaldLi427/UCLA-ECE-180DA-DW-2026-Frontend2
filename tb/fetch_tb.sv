module fetch_tb;

    import rv32_ooo_pkg::*;
    import fe_pkg::*;

    logic          clk, rst_ni;
    logic          redirect;
    logic [31:0]   redirect_pc;
    logic [31:0]   lookup_pc;
    logic          btb_hit, btb_is_cond, tage_taken;
    logic [31:0]   btb_target;
    logic [31:0]   address;
    logic          read_enable;
    logic [63:0]   data;
    logic [1:0]    error;
    logic          out_valid, out_ready;
    fetch_packet_t pkt;

    logic [31:0] rom [0:255];
    logic [31:0] got_pc [0:63];
    integer      n_got;
    integer      error_count, k;
    logic [31:0] held_pc, held_inst;

    fetch dut (
        .clk_i(clk), .rst_ni(rst_ni),
        .redirect_i(redirect), .redirect_pc_i(redirect_pc),
        .lookup_pc_o(lookup_pc), .btb_hit_i(btb_hit), .btb_is_cond_i(btb_is_cond),
        .btb_target_i(btb_target), .tage_taken_i(tage_taken),
        .mem_address_o(address), .mem_read_enable_o(read_enable),
        .mem_data_i(data), .mem_error_i(error),
        .out_valid_o(out_valid), .out_ready_i(out_ready), .out_packet_o(pkt)
    );

    always #5 clk = ~clk;

    assign btb_hit     = (lookup_pc == 32'h48);
    assign btb_is_cond = 1'b1;
    assign tage_taken  = 1'b1;
    assign btb_target  = 32'h80;

    always @(posedge clk) begin
        if (read_enable) begin
            data  <= {rom[address[9:2] + 1], rom[address[9:2]]};
            error <= 2'b00;
        end
        if (rst_ni && out_valid && out_ready && !redirect) begin
            got_pc[n_got] <= pkt.pc;
            n_got <= n_got + 1;
        end
    end

    task automatic check(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            error_count = error_count + 1;
            $display("FAIL %s: got %h expected %h", name, got, exp);
        end
    endtask

    initial begin
        for (k = 0; k < 256; k = k + 1) rom[k] = 32'hA0000000 + 4 * k;
        clk = 0;
        rst_ni = 0;
        redirect = 0;
        redirect_pc = 0;
        out_ready = 1;
        n_got = 0;
        error_count = 0;

        repeat (2) @(posedge clk);
        #1 rst_ni = 1;
        @(negedge clk);
        check("reset pc", address, 32'h0);
        check("read_enable after reset", read_enable, 1);

        repeat (3) @(negedge clk);
        check("inst0 is at pc", pkt.inst0, 32'hA0000000 + pkt.pc);
        check("inst1 is at pc + 4", pkt.inst1, 32'hA0000004 + pkt.pc);
        check("lane 1 valid", pkt.lane1_valid, 1);
        check("lane 0 predicted pc + 4", pkt.pred_next0, pkt.pc + 4);

        out_ready = 0;
        @(negedge clk);
        held_pc = pkt.pc;
        held_inst = pkt.inst0;
        for (k = 0; k < 3; k = k + 1) begin
            @(negedge clk);
            check("stall read_enable low", read_enable, 0);
            check("stall holds pc", pkt.pc, held_pc);
            check("stall holds pair", pkt.inst0, held_inst);
            check("stall pair still valid", out_valid, 1);
        end
        out_ready = 1;
        repeat (2) @(negedge clk);

        check("first pair at 0", got_pc[0], 32'h0);
        for (k = 1; k < n_got; k = k + 1) check("pc + 8 with no lost or repeated pair", got_pc[k], got_pc[k-1] + 8);

        redirect = 1;
        redirect_pc = 32'h44;
        @(negedge clk);
        redirect = 0;
        check("old pair dropped on redirect", out_valid, 0);
        @(negedge clk);
        check("redirect pc", pkt.pc, 32'h44);
        check("unaligned redirect lane 0", pkt.inst0, 32'hA0000044);
        check("unaligned redirect lane 1", pkt.inst1, 32'hA0000048);
        @(negedge clk);
        check("next pair", pkt.pc, 32'h4C);

        redirect = 1;
        redirect_pc = 32'h48;
        @(negedge clk);
        redirect = 0;
        @(negedge clk);
        check("pair at predicted branch", pkt.pc, 32'h48);
        check("lane 1 dropped after predicted taken", pkt.lane1_valid, 0);
        check("lane 0 predicted target", pkt.pred_next0, 32'h80);
        @(negedge clk);
        check("fetch follows prediction", pkt.pc, 32'h80);

        if (error_count == 0) $display("fetch_tb PASS: error_count = 0");
        else $display("fetch_tb FAIL: error_count = %0d", error_count);
        $finish;
    end

endmodule
