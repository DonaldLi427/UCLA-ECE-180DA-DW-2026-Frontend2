module btb_tb;

    logic        clk, rst_ni;
    logic [31:0] lookup_pc;
    logic        hit, is_cond;
    logic [31:0] target;
    logic        upd_valid, upd_taken, upd_cond;
    logic [31:0] upd_pc, upd_target;

    integer error_count;

    btb dut (
        .clk_i(clk), .rst_ni(rst_ni),
        .lookup_pc_i(lookup_pc), .hit_o(hit), .is_cond_o(is_cond), .target_o(target),
        .update_valid_i(upd_valid), .update_pc_i(upd_pc), .update_target_i(upd_target),
        .update_taken_i(upd_taken), .update_is_cond_i(upd_cond)
    );

    always #5 clk = ~clk;

    task automatic check(input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            error_count = error_count + 1;
            $display("FAIL %s: got %h expected %h", name, got, exp);
        end
    endtask

    task automatic update(input logic [31:0] pc, input logic [31:0] tgt, input logic taken, input logic cond);
        upd_valid = 1; upd_pc = pc; upd_target = tgt; upd_taken = taken; upd_cond = cond;
        @(posedge clk);
        #1 upd_valid = 0;
    endtask

    initial begin
        clk = 0;
        rst_ni = 0;
        error_count = 0;
        upd_valid = 0;
        lookup_pc = 0;
        repeat (2) @(posedge clk);
        #1 rst_ni = 1;

        lookup_pc = 32'h100; #1;
        check("cold lookup misses", hit, 0);

        update(32'h100, 32'h40, 1, 1);
        lookup_pc = 32'h100; #1;
        check("hit after taken branch", hit, 1);
        check("correct target", target, 32'h40);
        check("marked conditional", is_cond, 1);

        update(32'h200, 32'h80, 0, 1);
        lookup_pc = 32'h200; #1;
        check("not-taken branch not stored", hit, 0);

        lookup_pc = 32'h180; #1;
        check("same slot different tag misses", hit, 0);

        update(32'h180, 32'hC0, 1, 0);
        lookup_pc = 32'h180; #1;
        check("jump entry hits", hit, 1);
        check("jump target", target, 32'hC0);
        check("jump not conditional", is_cond, 0);
        lookup_pc = 32'h100; #1;
        check("old entry replaced", hit, 0);

        if (error_count == 0) $display("btb_tb PASS: error_count = 0");
        else $display("btb_tb FAIL: error_count = %0d", error_count);
        $finish;
    end

endmodule
