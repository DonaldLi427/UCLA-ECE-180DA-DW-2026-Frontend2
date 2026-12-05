module tage_tb;

    logic        clk, rst_ni;
    logic [31:0] lookup_pc;
    logic        taken;
    logic        upd_valid, upd_taken;
    logic [31:0] upd_pc;

    integer error_count, k, wrong, total, first_right;

    tage dut (
        .clk_i(clk), .rst_ni(rst_ni),
        .lookup_pc_i(lookup_pc), .taken_o(taken),
        .update_valid_i(upd_valid), .update_pc_i(upd_pc), .update_taken_i(upd_taken)
    );

    always #5 clk = ~clk;

    task automatic run_branch(input logic [31:0] pc, input logic outcome);
        lookup_pc = pc;
        #1;
        total = total + 1;
        if (taken != outcome) wrong = wrong + 1;
        upd_valid = 1;
        upd_pc    = pc;
        upd_taken = outcome;
        @(posedge clk);
        #1 upd_valid = 0;
    endtask

    task automatic reset_dut;
        rst_ni = 0;
        repeat (2) @(posedge clk);
        #1 rst_ni = 1;
        wrong = 0;
        total = 0;
    endtask

    initial begin
        clk = 0;
        error_count = 0;
        upd_valid = 0;
        lookup_pc = 0;

        reset_dut;
        first_right = -1;
        for (k = 0; k < 20; k = k + 1) begin
            lookup_pc = 32'h40; #1;
            if (taken && first_right < 0) first_right = k;
            run_branch(32'h40, 1);
        end
        $display("20-iteration taken loop: %0d wrong out of %0d, predicts taken from iteration %0d", wrong, total, first_right);
        if (first_right > 3 || first_right < 0) begin
            error_count = error_count + 1;
            $display("FAIL taken loop not learned within 3 iterations");
        end

        reset_dut;
        for (k = 0; k < 80; k = k + 1) run_branch(32'h80, k % 2);
        $display("alternating T, NT: %0d wrong out of %0d (%0d%% correct)", wrong, total, 100 * (total - wrong) / total);
        if ((total - wrong) * 100 < total * 85) begin
            error_count = error_count + 1;
            $display("FAIL alternating accuracy below 85%%");
        end

        if (error_count == 0) $display("tage_tb PASS: error_count = 0");
        else $display("tage_tb FAIL: error_count = %0d", error_count);
        $finish;
    end

endmodule
