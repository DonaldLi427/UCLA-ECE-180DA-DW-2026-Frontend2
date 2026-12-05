module free_list_tb;

    import rv32_ooo_pkg::*;

    logic       clk, rst_ni;
    logic       alloc_req_0, alloc_req_1;
    logic [5:0] alloc_pdest_0, alloc_pdest_1;
    logic       has_space;
    logic       free_valid_0;
    logic [5:0] free_preg_0;
    logic       save_checkpoint;
    logic       restore_mispredict;
    free_count_t count;

    integer error_count, test_errors, tests_passed, tests_failed, k;
    logic [5:0] p0;

    free_list dut (
        .clk_i(clk), .rst_ni(rst_ni),
        .alloc_req_0_i(alloc_req_0), .alloc_req_1_i(alloc_req_1),
        .alloc_pdest_0_o(alloc_pdest_0), .alloc_pdest_1_o(alloc_pdest_1), .has_space_o(has_space),
        .free_valid_0_i(free_valid_0), .free_preg_0_i(free_preg_0),
        .save_checkpoint_i(save_checkpoint), .restore_mispredict_i(restore_mispredict),
        .count_o(count)
    );

    always #5 clk = ~clk;

    task check(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            test_errors = test_errors + 1;
            $display("  FAIL %s: got %0d expected %0d", name, got, exp);
        end
    endtask

    task start_test(input string name);
        $display("TEST %s", name);
        test_errors = 0;
    endtask

    task end_test;
        if (test_errors == 0) begin
            tests_passed = tests_passed + 1;
            $display("  PASS");
        end else begin
            tests_failed = tests_failed + 1;
            error_count = error_count + test_errors;
        end
    endtask

    task idle;
        alloc_req_0 = 0; alloc_req_1 = 0;
        free_valid_0 = 0; save_checkpoint = 0; restore_mispredict = 0;
    endtask

    task step;
        @(posedge clk);
        #1;
        idle;
    endtask

    task do_reset;
        rst_ni = 0;
        idle;
        repeat (2) @(posedge clk);
        #1 rst_ni = 1;
    endtask

    initial begin
        clk = 0;
        error_count = 0;
        tests_passed = 0;
        tests_failed = 0;

        start_test("reset and dual allocation");
        do_reset;
        check("reset count", count, 32);
        alloc_req_0 = 1; alloc_req_1 = 1; #1;
        check("alloc_pdest_0 same cycle", alloc_pdest_0, 32);
        check("alloc_pdest_1 same cycle", alloc_pdest_1, 33);
        check("has_space", has_space, 1);
        step;
        check("count after two", count, 30);
        alloc_req_1 = 1; #1;
        check("lane 1 gets head when lane 0 idle", alloc_pdest_1, 34);
        idle;
        end_test;

        start_test("exhaustion stall");
        do_reset;
        for (k = 0; k < 15; k = k + 1) begin
            alloc_req_0 = 1; alloc_req_1 = 1; step;
        end
        alloc_req_0 = 1; step;
        check("count is 1", count, 1);
        alloc_req_0 = 1; alloc_req_1 = 1; #1;
        check("has_space low", has_space, 0);
        p0 = alloc_pdest_0;
        step;
        check("count holds", count, 1);
        alloc_req_0 = 1; #1;
        check("head holds", alloc_pdest_0, p0);
        idle;
        free_valid_0 = 1; free_preg_0 = 6'd40; step;
        alloc_req_0 = 1; alloc_req_1 = 1; #1;
        check("has_space after retire", has_space, 1);
        step;
        check("both allocated together", count, 0);
        end_test;

        start_test("fifo wrap-around");
        do_reset;
        for (k = 0; k < 16; k = k + 1) begin
            alloc_req_0 = 1; alloc_req_1 = 1; step;
        end
        for (k = 0; k < 32; k = k + 1) begin
            free_valid_0 = 1; free_preg_0 = 63 - k; step;
        end
        check("count after wrap", count, 32);
        alloc_req_0 = 1; alloc_req_1 = 1; #1;
        check("wrapped order lane 0", alloc_pdest_0, 63);
        check("wrapped order lane 1", alloc_pdest_1, 62);
        idle;
        end_test;

        start_test("branch_mispredict rollback");
        do_reset;
        alloc_req_0 = 1; save_checkpoint = 1; step;
        check("checkpoint count", count, 31);
        alloc_req_0 = 1; #1; p0 = alloc_pdest_0; idle;
        alloc_req_0 = 1; alloc_req_1 = 1; step;
        alloc_req_0 = 1; alloc_req_1 = 1; step;
        check("count after speculative", count, 27);
        restore_mispredict = 1; step;
        check("count restored in one cycle", count, 31);
        alloc_req_0 = 1; #1;
        check("head restored", alloc_pdest_0, p0);
        idle;
        end_test;

        start_test("simultaneous retire and rollback");
        do_reset;
        alloc_req_0 = 1; step;
        save_checkpoint = 1; step;
        alloc_req_0 = 1; alloc_req_1 = 1; step;
        free_valid_0 = 1; free_preg_0 = 6'd32; restore_mispredict = 1; step;
        check("count at drain", count, 32);
        end_test;

        start_test("retire between checkpoint and rollback");
        do_reset;
        alloc_req_0 = 1; step;
        alloc_req_0 = 1; save_checkpoint = 1; step;
        alloc_req_0 = 1; alloc_req_1 = 1; step;
        free_valid_0 = 1; free_preg_0 = 6'd32; step;
        restore_mispredict = 1; step;
        check("count keeps earlier retire", count, 31);
        alloc_req_0 = 1; #1;
        check("next register after restore", alloc_pdest_0, 34);
        idle;
        end_test;

        $display("free_list_tb: %0d passed, %0d failed, error_count = %0d", tests_passed, tests_failed, error_count);
        $finish;
    end

endmodule
