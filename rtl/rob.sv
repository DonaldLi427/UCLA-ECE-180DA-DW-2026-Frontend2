module rob
    import rv32_ooo_pkg::*;
(
    input  logic              clk_i,
    input  logic              rst_ni,

    input  logic              in_valid_i,
    output logic              in_ready_o,
    input  renamed_uop_t      in_lane0_i,
    input  renamed_uop_t      in_lane1_i,
    input  logic              in_lane1_valid_i,
    input  phys_reg_t         in_old_pdst_0_i,
    input  phys_reg_t         in_old_pdst_1_i,

    output lane_count_t       dispatch_count_o,
    output renamed_bundle_t   dispatch_bundle_o,
    input  lane_count_t       dispatch_accept_count_i,

    input  logic              completion_valid_0_i,
    input  execution_result_t completion_0_i,
    input  logic              completion_valid_1_i,
    input  execution_result_t completion_1_i,

    input  logic              branch_resolve_valid_i,
    input  logic              branch_mispredict_i,
    input  rob_tag_t          branch_result_tag_i,

    output rob_tag_t          rob_head_tag_o,
    output logic              retire_valid_o,
    output rob_tag_t          retire_tag_o,
    output logic              free_valid_0_o,
    output phys_reg_t         free_preg_0_o,

    output logic              halted_o,
    output logic [4:0]        count_o
);

    logic      valid_q [0:15];
    logic      done_q  [0:15];
    logic      dest_q  [0:15];
    logic      exc_q   [0:15];
    phys_reg_t old_q   [0:15];
    rob_tag_t  tag_q   [0:15];

    logic         b0_v, b1_v;
    renamed_uop_t b0, b1;
    phys_reg_t    b0_old, b1_old;

    rob_tag_t    head_q, tail_q, tail_plus1;
    lane_count_t b_count;
    logic [4:0]  space;
    logic [3:0]  hslot;
    logic        restore;
    integer i;

    assign restore    = branch_resolve_valid_i && branch_mispredict_i;
    assign tail_plus1 = increment_rob_tag(tail_q, 2'd1);

    assign count_o = 5'(rob_tag_distance(tail_q, head_q));
    assign space   = 5'd16 - count_o;
    assign b_count = lane_count_t'({1'b0, b0_v} + {1'b0, b1_v});

    assign dispatch_count_o = (5'(b_count) <= space) ? b_count : lane_count_t'(space);
    assign in_ready_o       = (dispatch_accept_count_i == b_count) && !restore;

    always_comb begin
        dispatch_bundle_o = '0;
        if (b0_v) begin
            dispatch_bundle_o.lane0         = b0;
            dispatch_bundle_o.lane0.rob_tag = tail_q;
        end
        if (b1_v) begin
            dispatch_bundle_o.lane1         = b1;
            dispatch_bundle_o.lane1.rob_tag = tail_plus1;
        end
    end

    assign hslot          = head_q.index;
    assign rob_head_tag_o = head_q;
    assign halted_o       = valid_q[hslot] && exc_q[hslot];
    assign retire_valid_o = valid_q[hslot] && done_q[hslot] && !exc_q[hslot];
    assign retire_tag_o   = head_q;
    assign free_valid_0_o = retire_valid_o && dest_q[hslot];
    assign free_preg_0_o  = old_q[hslot];

    function automatic logic exception_of(input renamed_uop_t u);
        exception_of = u.decoded.illegal || u.decoded.fetch_error;
    endfunction

    always_ff @(posedge clk_i) begin
        if (!rst_ni) begin
            head_q <= '0;
            tail_q <= '0;
            b0_v   <= 1'b0;
            b1_v   <= 1'b0;
            b0     <= '0;
            b1     <= '0;
            b0_old <= '0;
            b1_old <= '0;
            for (i = 0; i < 16; i = i + 1) begin
                valid_q[i] <= 1'b0;
                done_q[i]  <= 1'b0;
                dest_q[i]  <= 1'b0;
                exc_q[i]   <= 1'b0;
                old_q[i]   <= '0;
                tag_q[i]   <= '0;
            end
        end else begin
            if (completion_valid_0_i && valid_q[completion_0_i.rob_tag.index] &&
                (tag_q[completion_0_i.rob_tag.index] == completion_0_i.rob_tag))
                done_q[completion_0_i.rob_tag.index] <= 1'b1;
            if (completion_valid_1_i && valid_q[completion_1_i.rob_tag.index] &&
                (tag_q[completion_1_i.rob_tag.index] == completion_1_i.rob_tag))
                done_q[completion_1_i.rob_tag.index] <= 1'b1;

            if (retire_valid_o) begin
                valid_q[hslot] <= 1'b0;
                head_q <= increment_rob_tag(head_q, 2'd1);
            end

            if (restore) begin
                for (i = 0; i < 16; i = i + 1) begin
                    if (valid_q[i] && (rob_tag_distance(tag_q[i], head_q) > rob_tag_distance(branch_result_tag_i, head_q)))
                        valid_q[i] <= 1'b0;
                end
                tail_q <= increment_rob_tag(branch_result_tag_i, 2'd1);
                b0_v   <= 1'b0;
                b1_v   <= 1'b0;
            end else begin
                if (dispatch_accept_count_i >= 2'd1) begin
                    valid_q[tail_q.index] <= 1'b1;
                    done_q[tail_q.index]  <= 1'b0;
                    dest_q[tail_q.index]  <= b0.has_destination;
                    exc_q[tail_q.index]   <= exception_of(b0);
                    old_q[tail_q.index]   <= b0_old;
                    tag_q[tail_q.index]   <= tail_q;
                end
                if (dispatch_accept_count_i == 2'd2) begin
                    valid_q[tail_plus1.index] <= 1'b1;
                    done_q[tail_plus1.index]  <= 1'b0;
                    dest_q[tail_plus1.index]  <= b1.has_destination;
                    exc_q[tail_plus1.index]   <= exception_of(b1);
                    old_q[tail_plus1.index]   <= b1_old;
                    tag_q[tail_plus1.index]   <= tail_plus1;
                end
                tail_q <= increment_rob_tag(tail_q, dispatch_accept_count_i);

                if (in_valid_i && in_ready_o) begin
                    b0_v   <= 1'b1;
                    b0     <= in_lane0_i;
                    b0_old <= in_old_pdst_0_i;
                    b1_v   <= in_lane1_valid_i;
                    b1     <= in_lane1_i;
                    b1_old <= in_old_pdst_1_i;
                end else if (dispatch_accept_count_i == 2'd1 && b_count == 2'd2) begin
                    b0_v   <= 1'b1;
                    b0     <= b1;
                    b0_old <= b1_old;
                    b1_v   <= 1'b0;
                end else if (dispatch_accept_count_i == b_count) begin
                    b0_v <= 1'b0;
                    b1_v <= 1'b0;
                end

                if (branch_resolve_valid_i && !(in_valid_i && in_ready_o)) begin
                    b0.under_unresolved_branch <= 1'b0;
                    b1.under_unresolved_branch <= 1'b0;
                end
            end
        end
    end

endmodule
