module tb_frontend;

    import rv32_ooo_pkg::*;

    logic clk;
    logic rst_ni;

    instruction_memory_if imem ();
    frontend_backend_if   fb (.clk_i(clk), .rst_ni(rst_ni));

    logic [31:0] branch_count, mispredict_count;
    logic        halted;

    frontend_top dut (
        .clk_i(clk), .rst_ni(rst_ni),
        .imem(imem), .fb(fb),
        .branch_count_o(branch_count), .mispredict_count_o(mispredict_count), .halted_o(halted)
    );

    logic [31:0] rom   [0:255];
    logic [31:0] trace [0:1023];
    integer      trace_len;

    always #5 clk = ~clk;

    function automatic logic [31:0] rom_word(input logic [31:0] a);
        if (a[1:0] != 2'b00 || a >= 32'd1024) rom_word = 32'd0;
        else rom_word = rom[a[9:2]];
    endfunction

    function automatic logic rom_bad(input logic [31:0] a);
        rom_bad = (a[1:0] != 2'b00) || (a >= 32'd1024);
    endfunction

    always @(posedge clk) begin
        if (imem.read_enable) begin
            imem.data  <= {rom_word(imem.address + 32'd4), rom_word(imem.address)};
            imem.error <= {rom_bad(imem.address + 32'd4), rom_bad(imem.address)};
        end
    end

    integer seed;
    integer cycle;
    integer error_count;
    integer k;
    integer retired;
    integer redirects_checked;
    integer seq;
    logic   on_path;
    logic   past_halt;
    logic   expect_redirect;
    logic [31:0] redirect_target;
    rob_tag_t expect_retire_tag;

    phys_reg_t ref_map [0:31];

    logic            inf_valid    [0:15];
    rob_tag_t        inf_tag      [0:15];
    integer          inf_seq      [0:15];
    integer          inf_ready    [0:15];
    logic            inf_branch   [0:15];
    logic            inf_resolved [0:15];
    logic            inf_mis      [0:15];
    logic [31:0]     inf_actual   [0:15];
    logic            inf_exc      [0:15];
    logic            ret_onpath   [0:15];
    integer          ret_index    [0:15];

    task automatic fail(input string msg);
        error_count = error_count + 1;
        if (error_count <= 20) $display("ERROR cycle %0d: %s", cycle, msg);
    endtask

    function automatic logic branch_outstanding();
        branch_outstanding = 1'b0;
        for (int s = 0; s < 16; s++)
            if (inf_valid[s] && inf_branch[s] && !inf_resolved[s]) branch_outstanding = 1'b1;
    endfunction

    task automatic take_uop(input renamed_uop_t u);
        int s;
        logic under_expected;
        s = u.rob_tag.index;
        under_expected = branch_outstanding();
        seq = seq + 1;
        inf_valid[s]    = 1'b1;
        inf_tag[s]      = u.rob_tag;
        inf_seq[s]      = seq;
        inf_ready[s]    = cycle + 1 + ($urandom % 5);
        inf_branch[s]   = is_control_flow(u.decoded);
        inf_resolved[s] = 1'b0;
        inf_mis[s]      = 1'b0;
        inf_actual[s]   = u.decoded.predicted_next_pc;
        inf_exc[s]      = u.decoded.illegal || u.decoded.fetch_error;
        ret_onpath[s]   = 1'b0;

        if (u.under_unresolved_branch !== under_expected)
            fail($sformatf("pc %h under_unresolved_branch = %0d, expected %0d", u.decoded.pc, u.under_unresolved_branch, under_expected));

        if (on_path && !past_halt) begin
            if (expect_redirect) begin
                redirects_checked = redirects_checked + 1;
                if (u.decoded.pc !== redirect_target)
                    fail($sformatf("first instruction after redirect is %h, expected %h", u.decoded.pc, redirect_target));
                expect_redirect = 1'b0;
            end
            if (u.decoded.pc !== trace[k])
                fail($sformatf("dispatched pc %h, expected %h (trace entry %0d)", u.decoded.pc, trace[k], k));
            if (u.decoded.uses_rs1 && u.psrc1 !== ref_map[u.decoded.rs1])
                fail($sformatf("pc %h psrc1 p%0d, expected p%0d", u.decoded.pc, u.psrc1, ref_map[u.decoded.rs1]));
            if (u.decoded.uses_rs2 && u.psrc2 !== ref_map[u.decoded.rs2])
                fail($sformatf("pc %h psrc2 p%0d, expected p%0d", u.decoded.pc, u.psrc2, ref_map[u.decoded.rs2]));
            if (u.has_destination) begin
                if (u.decoded.rd == 5'd0) fail("x0 given a destination");
                ref_map[u.decoded.rd] = u.pdst;
            end
            ret_onpath[s] = 1'b1;
            ret_index[s]  = k;
            k = k + 1;
            if (inf_exc[s]) begin
                past_halt = 1'b1;
            end else if (inf_branch[s]) begin
                inf_actual[s] = trace[k];
                inf_mis[s]    = (u.decoded.predicted_next_pc !== trace[k]);
                if (inf_mis[s]) on_path = 1'b0;
            end else if (u.decoded.predicted_next_pc !== u.decoded.pc + 32'd4) begin
                fail($sformatf("non-branch pc %h predicted next %h", u.decoded.pc, u.decoded.predicted_next_pc));
            end
        end
    endtask

    always @(negedge clk) begin
        int  s, b, done_n, accept, free_total;
        logic resolve_now;
        if (rst_ni) begin
            cycle = cycle + 1;

            free_total = int'(dut.u_free_list.count_q) + 32;
            for (int e = 0; e < 16; e++)
                if (dut.u_rob.valid_q[e] && dut.u_rob.dest_q[e]) free_total = free_total + 1;
            if (dut.u_rob.b0_v && dut.u_rob.b0.has_destination) free_total = free_total + 1;
            if (dut.u_rob.b1_v && dut.u_rob.b1.has_destination) free_total = free_total + 1;
            if (free_total != 64) fail($sformatf("physical register count is %0d, expected 64", free_total));

            if (fb.retire_valid) begin
                s = fb.retire_tag.index;
                if (fb.retire_tag !== expect_retire_tag) fail("retire out of order");
                if (!ret_onpath[s]) fail("wrong-path instruction retired");
                else if (ret_index[s] != retired) fail($sformatf("retired trace entry %0d, expected %0d", ret_index[s], retired));
                retired = retired + 1;
                expect_retire_tag = increment_rob_tag(expect_retire_tag, 2'd1);
            end

            fb.branch_resolve_valid = 1'b0;
            fb.branch_mispredict    = 1'b0;
            fb.branch_result_tag    = '0;
            fb.branch_result_pc     = '0;
            resolve_now = 1'b0;
            b = -1;
            for (int e = 0; e < 16; e++)
                if (inf_valid[e] && inf_branch[e] && !inf_resolved[e] && inf_ready[e] <= cycle) b = e;
            if (b >= 0) begin
                resolve_now = 1'b1;
                inf_resolved[b] = 1'b1;
                fb.branch_resolve_valid = 1'b1;
                fb.branch_mispredict    = inf_mis[b];
                fb.branch_result_tag    = inf_tag[b];
                fb.branch_result_pc     = inf_actual[b];
                if (inf_mis[b]) begin
                    for (int e = 0; e < 16; e++)
                        if (inf_valid[e] && inf_seq[e] > inf_seq[b]) inf_valid[e] = 1'b0;
                    if (!past_halt) begin
                        on_path = 1'b1;
                        expect_redirect = 1'b1;
                        redirect_target = inf_actual[b];
                    end
                end
            end

            fb.completion_valid_0 = 1'b0;
            fb.completion_valid_1 = 1'b0;
            fb.completion_0 = '0;
            fb.completion_1 = '0;
            done_n = 0;
            for (int e = 0; e < 16; e++) begin
                if (done_n < 2 && inf_valid[e] && !inf_exc[e] && inf_ready[e] <= cycle &&
                    (!inf_branch[e] || (inf_resolved[e] && e != b))) begin
                    if (done_n == 0) begin
                        fb.completion_valid_0 = 1'b1;
                        fb.completion_0.rob_tag = inf_tag[e];
                    end else begin
                        fb.completion_valid_1 = 1'b1;
                        fb.completion_1.rob_tag = inf_tag[e];
                    end
                    inf_valid[e] = 1'b0;
                    done_n = done_n + 1;
                end
            end

            accept = 0;
            if (!resolve_now) begin
                accept = $urandom % 3;
                if (accept > int'(fb.dispatch_count)) accept = int'(fb.dispatch_count);
            end
            fb.dispatch_accept_count = lane_count_t'(accept);
            if (accept >= 1) take_uop(fb.dispatch_bundle.lane0);
            if (accept == 2) take_uop(fb.dispatch_bundle.lane1);
        end
    end

    initial begin
        if (!$value$plusargs("seed=%d", seed)) seed = 1;
        void'($urandom(seed));
        $readmemh("tb/program.hex", rom);
        for (int t = 0; t < 1024; t++) trace[t] = 32'hffffffff;
        $readmemh("tb/trace.hex", trace);
        trace_len = 0;
        while (trace_len < 1024 && trace[trace_len] !== 32'hffffffff) trace_len = trace_len + 1;

        clk = 0;
        rst_ni = 0;
        cycle = 0;
        error_count = 0;
        k = 0;
        retired = 0;
        redirects_checked = 0;
        seq = 0;
        on_path = 1'b1;
        past_halt = 1'b0;
        expect_redirect = 1'b0;
        redirect_target = '0;
        expect_retire_tag = '0;
        for (int r = 0; r < 32; r++) ref_map[r] = phys_reg_t'(r);
        for (int e = 0; e < 16; e++) begin
            inf_valid[e] = 1'b0;
            ret_onpath[e] = 1'b0;
        end
        imem.data  = '0;
        imem.error = '0;
        fb.dispatch_accept_count = '0;
        fb.completion_valid_0 = 1'b0;
        fb.completion_valid_1 = 1'b0;
        fb.completion_0 = '0;
        fb.completion_1 = '0;
        fb.branch_resolve_valid = 1'b0;
        fb.branch_mispredict = 1'b0;
        fb.branch_result_tag = '0;
        fb.branch_result_pc = '0;

        repeat (3) @(posedge clk);
        #1 rst_ni = 1;

        while (!(halted && retired == trace_len - 1) && cycle < 20000) @(posedge clk);
        repeat (2) @(posedge clk);

        if (cycle >= 20000) fail($sformatf("timeout: retired %0d of %0d", retired, trace_len - 1));
        if (retired != trace_len - 1) fail($sformatf("retired %0d instructions, expected %0d", retired, trace_len - 1));

        $display("seed %0d: %0d instructions retired in %0d cycles, %0d branches, %0d mispredicts, %0d redirects checked",
                 seed, retired, cycle, branch_count, mispredict_count, redirects_checked);
        if (error_count == 0) $display("tb_frontend PASS: error_count = 0");
        else $display("tb_frontend FAIL: error_count = %0d", error_count);
        $finish;
    end

endmodule
