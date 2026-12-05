module rob_tb;

    import rv32_ooo_pkg::*;

    logic              clk, rst_ni;
    logic              in_valid, in_ready, in_lane1_valid;
    renamed_uop_t      in0, in1;
    phys_reg_t         in_old0, in_old1;
    lane_count_t       dispatch_count, accept;
    renamed_bundle_t   bundle;
    logic              cv0, cv1;
    execution_result_t c0, c1;
    logic              resolve, mispredict;
    rob_tag_t          br_tag;
    rob_tag_t          head_tag, retire_tag;
    logic              retire_valid, free_valid, halted;
    phys_reg_t         free_preg;
    logic [4:0]        count;

    logic   partial;
    integer error_count, k, n_ret;
    rob_tag_t  last_ret;
    phys_reg_t next_id;

    rob dut (
        .clk_i(clk), .rst_ni(rst_ni),
        .in_valid_i(in_valid), .in_ready_o(in_ready),
        .in_lane0_i(in0), .in_lane1_i(in1), .in_lane1_valid_i(in_lane1_valid),
        .in_old_pdst_0_i(in_old0), .in_old_pdst_1_i(in_old1),
        .dispatch_count_o(dispatch_count), .dispatch_bundle_o(bundle), .dispatch_accept_count_i(accept),
        .completion_valid_0_i(cv0), .completion_0_i(c0), .completion_valid_1_i(cv1), .completion_1_i(c1),
        .branch_resolve_valid_i(resolve), .branch_mispredict_i(mispredict), .branch_result_tag_i(br_tag),
        .rob_head_tag_o(head_tag), .retire_valid_o(retire_valid), .retire_tag_o(retire_tag),
        .free_valid_0_o(free_valid), .free_preg_0_o(free_preg),
        .halted_o(halted), .count_o(count)
    );

    always #5 clk = ~clk;

    assign accept = partial ? ((dispatch_count > 2'd1) ? 2'd1 : dispatch_count) : dispatch_count;

    always @(posedge clk) begin
        if (rst_ni && retire_valid) begin
            if (n_ret != 0 && retire_tag != increment_rob_tag(last_ret, 2'd1)) begin
                error_count = error_count + 1;
                $display("FAIL retire out of order");
            end
            last_ret = retire_tag;
            n_ret = n_ret + 1;
        end
    end

    task automatic check(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            error_count = error_count + 1;
            $display("FAIL %s: got %0d expected %0d", name, got, exp);
        end
    endtask

    task automatic idle;
        in_valid = 0;
        cv0 = 0; cv1 = 0; c0 = '0; c1 = '0;
        resolve = 0; mispredict = 0;
    endtask

    task automatic step;
        @(posedge clk);
        #1;
        idle;
    endtask

    task automatic feed2(input logic bad);
        in_valid = 1;
        in0 = '0; in1 = '0;
        in0.has_destination = 1; in0.pdst = next_id;
        in1.has_destination = 1; in1.pdst = next_id + 1;
        in1.decoded.illegal = bad;
        in_old0 = next_id + 20; in_old1 = next_id + 21;
        in_lane1_valid = 1;
        next_id = next_id + 2;
        step;
    endtask

    function automatic rob_tag_t t(input integer n);
        t = rob_tag_t'(n);
    endfunction

    task automatic complete2(input rob_tag_t a, input rob_tag_t b);
        cv0 = 1; c0.rob_tag = a;
        cv1 = 1; c1.rob_tag = b;
        step;
    endtask

    task automatic complete1(input rob_tag_t a);
        cv0 = 1; c0.rob_tag = a;
        step;
    endtask

    initial begin
        clk = 0;
        rst_ni = 0;
        error_count = 0;
        n_ret = 0;
        next_id = 0;
        partial = 0;
        idle;
        repeat (2) @(posedge clk);
        #1 rst_ni = 1;

        for (k = 0; k < 4; k = k + 1) feed2(0);
        step;
        check("8 uops dispatched", count, 8);
        check("head tag", head_tag, 0);

        resolve = 1; mispredict = 1; br_tag = t(4);
        step;
        check("entries 0 to 4 kept", count, 5);

        complete2(t(3), t(1));
        check("nothing retires before #0", n_ret, 0);
        complete2(t(0), t(2));
        complete1(t(6));
        complete1(t(4));
        repeat (6) step;
        check("five retired in order", n_ret, 5);
        check("squashed #6 not retired", count, 0);

        partial = 1;
        feed2(0);
        check("bundle waiting", dispatch_count, 2);
        #1 check("upstream held on partial accept", in_ready, 0);
        check("lane 0 tag", bundle.lane0.rob_tag, 5);
        check("lane 1 tag", bundle.lane1.rob_tag, 6);
        step;
        check("lane 1 shifted to lane 0", dispatch_count, 1);
        check("shifted uop", bundle.lane0.pdst, next_id - 1);
        check("shifted uop gets next tag", bundle.lane0.rob_tag, 6);
        partial = 0;
        step;
        complete2(t(5), t(6));
        repeat (3) step;
        check("drained", count, 0);

        for (k = 0; k < 32; k = k + 1) begin
            feed2(0);
            step;
            complete2(rob_tag_t'(flatten_rob_tag(dut.tail_q) - 6'd2), rob_tag_t'(flatten_rob_tag(dut.tail_q) - 6'd1));
        end
        repeat (4) step;
        check("64 more retired across tag wrap", n_ret, 71);

        feed2(0);
        step;
        complete1(rob_tag_t'(flatten_rob_tag(head_tag) - 6'd16));
        repeat (2) step;
        check("stale generation ignored", count, 2);
        complete2(head_tag, increment_rob_tag(head_tag, 2'd1));
        repeat (2) step;

        feed2(1);
        step;
        complete1(head_tag);
        repeat (3) step;
        check("halts at illegal instruction", halted, 1);
        check("illegal instruction not retired", count, 1);

        if (error_count == 0) $display("rob_tb PASS: error_count = 0");
        else $display("rob_tb FAIL: error_count = %0d", error_count);
        $finish;
    end

endmodule
