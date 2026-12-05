module rename_tb;

    import rv32_ooo_pkg::*;
    import fe_pkg::*;

    logic           clk, rst_ni;
    logic           in_valid, in_ready;
    decode_packet_t pkt;
    logic           alloc_req_0, alloc_req_1, has_space, save_checkpoint;
    phys_reg_t      alloc_pdest_0, alloc_pdest_1;
    logic           resolve, mispredict;
    logic           out_valid, out_ready, out_lane1_valid;
    renamed_uop_t   out0, out1;
    phys_reg_t      old0, old1;
    logic           pending, is_cond;
    logic [31:0]    br_pc;
    free_count_t    count;

    integer    error_count, k;
    phys_reg_t saved_rat [0:31];

    rename dut (
        .clk_i(clk), .rst_ni(rst_ni),
        .in_valid_i(in_valid), .in_ready_o(in_ready), .in_packet_i(pkt),
        .alloc_req_0_o(alloc_req_0), .alloc_req_1_o(alloc_req_1),
        .alloc_pdest_0_i(alloc_pdest_0), .alloc_pdest_1_i(alloc_pdest_1),
        .has_space_i(has_space), .save_checkpoint_o(save_checkpoint),
        .branch_resolve_valid_i(resolve), .branch_mispredict_i(mispredict),
        .out_valid_o(out_valid), .out_ready_i(out_ready),
        .out_lane0_o(out0), .out_lane1_o(out1), .out_lane1_valid_o(out_lane1_valid),
        .out_old_pdst_0_o(old0), .out_old_pdst_1_o(old1),
        .branch_pending_o(pending), .branch_pc_o(br_pc), .branch_is_cond_o(is_cond)
    );

    free_list fl (
        .clk_i(clk), .rst_ni(rst_ni),
        .alloc_req_0_i(alloc_req_0), .alloc_req_1_i(alloc_req_1),
        .alloc_pdest_0_o(alloc_pdest_0), .alloc_pdest_1_o(alloc_pdest_1), .has_space_o(has_space),
        .free_valid_0_i(1'b0), .free_preg_0_i('0),
        .save_checkpoint_i(save_checkpoint), .restore_mispredict_i(resolve && mispredict),
        .count_o(count)
    );

    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (rst_ni && dut.rat_q[0] != '0) begin
            error_count = error_count + 1;
            $display("FAIL: x0 is not mapped to p0");
        end
    end

    function automatic decoded_uop_t mk(input logic [4:0] rs1, input logic [4:0] rs2, input logic [4:0] rd, input logic br);
        decoded_uop_t u;
        u = '0;
        u.rs1 = rs1;
        u.rs2 = rs2;
        u.rd = rd;
        u.uses_rs1 = (rs1 != 0);
        u.uses_rs2 = (rs2 != 0);
        u.writes_rd = (rd != 0) && !br;
        u.uop_class = br ? UOP_BRANCH : UOP_ALU;
        u.branch_op = br ? BR_BEQ : BR_NONE;
        u.pc = 32'h200;
        mk = u;
    endfunction

    task automatic check(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            error_count = error_count + 1;
            $display("FAIL %s: got %0d expected %0d", name, got, exp);
        end
    endtask

    task automatic none;
        in_valid = 0;
        pkt = '0;
        resolve = 0;
        mispredict = 0;
    endtask

    task automatic send(input decoded_uop_t a, input logic two, input decoded_uop_t b);
        in_valid = 1;
        pkt.lane0 = a;
        pkt.lane1 = b;
        pkt.lane1_valid = two;
    endtask

    task automatic step;
        @(posedge clk);
        #1;
        none;
    endtask

    initial begin
        clk = 0;
        rst_ni = 0;
        error_count = 0;
        out_ready = 1;
        none;
        repeat (2) @(posedge clk);
        #1 rst_ni = 1;

        send(mk(2, 3, 1, 0), 1, mk(1, 5, 4, 0));
        #1;
        check("bundle accepted", in_ready, 1);
        check("add x1 gets p32", out0.pdst, 32);
        check("add reads x2", out0.psrc1, 2);
        check("add reads x3", out0.psrc2, 3);
        check("sub reads new x1 in same cycle", out1.psrc1, 32);
        check("sub reads x5", out1.psrc2, 5);
        check("sub x4 gets p33", out1.pdst, 33);
        check("old x1", old0, 1);
        check("old x4", old1, 4);
        step;

        send(mk(1, 4, 0, 0), 0, '0);
        #1;
        check("x1 now p32", out0.psrc1, 32);
        check("x4 now p33", out0.psrc2, 33);
        check("no destination for x0", out0.has_destination, 0);
        step;

        for (k = 0; k < 32; k = k + 1) saved_rat[k] = dut.rat_q[k];
        send(mk(1, 4, 0, 1), 1, mk(0, 0, 9, 0));
        #1;
        check("checkpoint saved", save_checkpoint, 1);
        check("lane 1 waits behind branch", out_lane1_valid, 0);
        check("branch not under itself", out0.under_unresolved_branch, 0);
        step;
        check("branch pending", pending, 1);
        #1;
        check("deferred lane 1 renamed alone", out_valid, 1);
        check("deferred lane 1 under branch", out0.under_unresolved_branch, 1);
        step;

        send(mk(0, 0, 1, 0), 1, mk(0, 0, 4, 0));
        step;

        send(mk(0, 0, 0, 1), 0, '0);
        #1;
        check("second branch stalls", in_ready, 0);
        none;

        resolve = 1;
        mispredict = 1;
        step;
        for (k = 0; k < 32; k = k + 1) check("RAT entry restored", 32'(dut.rat_q[k]), 32'(saved_rat[k]));
        check("pending cleared", pending, 0);
        check("free list restored", 32'(count), 30);

        out_ready = 0;
        send(mk(0, 0, 8, 0), 0, '0);
        #1;
        check("stall when dispatch is full", in_ready, 0);
        out_ready = 1;
        #1;
        check("resume when dispatch frees", in_ready, 1);
        step;

        if (error_count == 0) $display("rename_tb PASS: error_count = 0");
        else $display("rename_tb FAIL: error_count = %0d", error_count);
        $finish;
    end

endmodule
