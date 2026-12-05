module rename
    import rv32_ooo_pkg::*;
    import fe_pkg::*;
(
    input  logic            clk_i,
    input  logic            rst_ni,

    input  logic            in_valid_i,
    output logic            in_ready_o,
    input  decode_packet_t  in_packet_i,

    output logic            alloc_req_0_o,
    output logic            alloc_req_1_o,
    input  phys_reg_t       alloc_pdest_0_i,
    input  phys_reg_t       alloc_pdest_1_i,
    input  logic            has_space_i,
    output logic            save_checkpoint_o,

    input  logic            branch_resolve_valid_i,
    input  logic            branch_mispredict_i,

    output logic            out_valid_o,
    input  logic            out_ready_i,
    output renamed_uop_t    out_lane0_o,
    output renamed_uop_t    out_lane1_o,
    output logic            out_lane1_valid_o,
    output phys_reg_t       out_old_pdst_0_o,
    output phys_reg_t       out_old_pdst_1_o,

    output logic            branch_pending_o,
    output logic [XLEN-1:0] branch_pc_o,
    output logic            branch_is_cond_o
);

    phys_reg_t rat_q      [0:31];
    phys_reg_t rat_ckpt_q [0:31];

    logic         left_valid_q;
    decoded_uop_t left_uop_q;
    logic         pending_q;
    logic [XLEN-1:0] pending_pc_q;
    logic         pending_cond_q;

    decoded_uop_t l0, l1;
    logic         l1_v;
    logic         l0_br, l1_br;
    logic         restore;
    logic         take0, take1, fire;
    logic         alloc0, alloc1;
    logic         under;
    integer i;

    assign restore = branch_resolve_valid_i && branch_mispredict_i;

    assign l0    = left_valid_q ? left_uop_q : in_packet_i.lane0;
    assign l1    = in_packet_i.lane1;
    assign l1_v  = !left_valid_q && in_valid_i && in_packet_i.lane1_valid;
    assign l0_br = is_control_flow(l0);
    assign l1_br = is_control_flow(l1);

    assign take0 = (left_valid_q || in_valid_i) && !(l0_br && pending_q) && out_ready_i && !restore;
    assign take1 = take0 && l1_v && !l0_br && !(l1_br && pending_q);

    assign alloc0 = take0 && l0.writes_rd;
    assign alloc1 = take1 && l1.writes_rd;
    assign alloc_req_0_o = alloc0;
    assign alloc_req_1_o = alloc1;

    assign fire       = take0 && has_space_i;
    assign in_ready_o = !left_valid_q && fire;

    assign save_checkpoint_o = fire && (l0_br || (take1 && l1_br));

    assign under = pending_q && !branch_resolve_valid_i;

    assign out_valid_o       = fire;
    assign out_lane1_valid_o = take1;

    always_comb begin
        out_lane0_o                         = '0;
        out_lane0_o.decoded                 = l0;
        out_lane0_o.psrc1                   = rat_q[l0.rs1];
        out_lane0_o.psrc2                   = rat_q[l0.rs2];
        out_lane0_o.pdst                    = alloc0 ? alloc_pdest_0_i : '0;
        out_lane0_o.has_destination         = alloc0;
        out_lane0_o.under_unresolved_branch = under;

        out_lane1_o                         = '0;
        out_lane1_o.decoded                 = l1;
        out_lane1_o.psrc1                   = (alloc0 && (l0.rd == l1.rs1)) ? alloc_pdest_0_i : rat_q[l1.rs1];
        out_lane1_o.psrc2                   = (alloc0 && (l0.rd == l1.rs2)) ? alloc_pdest_0_i : rat_q[l1.rs2];
        out_lane1_o.pdst                    = alloc1 ? alloc_pdest_1_i : '0;
        out_lane1_o.has_destination         = alloc1;
        out_lane1_o.under_unresolved_branch = under;
    end

    assign out_old_pdst_0_o = rat_q[l0.rd];
    assign out_old_pdst_1_o = (alloc0 && (l0.rd == l1.rd)) ? alloc_pdest_0_i : rat_q[l1.rd];

    assign branch_pending_o = pending_q;
    assign branch_pc_o      = pending_pc_q;
    assign branch_is_cond_o = pending_cond_q;

    always_ff @(posedge clk_i) begin
        if (!rst_ni) begin
            for (i = 0; i < 32; i = i + 1) begin
                rat_q[i]      <= phys_reg_t'(i);
                rat_ckpt_q[i] <= phys_reg_t'(i);
            end
            left_valid_q   <= 1'b0;
            left_uop_q     <= '0;
            pending_q      <= 1'b0;
            pending_pc_q   <= '0;
            pending_cond_q <= 1'b0;
        end else if (restore) begin
            for (i = 0; i < 32; i = i + 1) rat_q[i] <= rat_ckpt_q[i];
            left_valid_q <= 1'b0;
            pending_q    <= 1'b0;
        end else begin
            if (branch_resolve_valid_i) pending_q <= 1'b0;

            if (fire) begin
                if (alloc0) rat_q[l0.rd] <= alloc_pdest_0_i;
                if (alloc1) rat_q[l1.rd] <= alloc_pdest_1_i;

                if (l0_br) begin
                    pending_q      <= 1'b1;
                    pending_pc_q   <= l0.pc;
                    pending_cond_q <= (l0.uop_class == UOP_BRANCH);
                    for (i = 0; i < 32; i = i + 1) begin
                        if (alloc0 && (l0.rd == ARCH_REG_W'(i))) rat_ckpt_q[i] <= alloc_pdest_0_i;
                        else rat_ckpt_q[i] <= rat_q[i];
                    end
                end else if (take1 && l1_br) begin
                    pending_q      <= 1'b1;
                    pending_pc_q   <= l1.pc;
                    pending_cond_q <= (l1.uop_class == UOP_BRANCH);
                    for (i = 0; i < 32; i = i + 1) begin
                        if (alloc1 && (l1.rd == ARCH_REG_W'(i))) rat_ckpt_q[i] <= alloc_pdest_1_i;
                        else if (alloc0 && (l0.rd == ARCH_REG_W'(i))) rat_ckpt_q[i] <= alloc_pdest_0_i;
                        else rat_ckpt_q[i] <= rat_q[i];
                    end
                end

                if (left_valid_q) begin
                    left_valid_q <= 1'b0;
                end else if (l1_v && !take1) begin
                    left_valid_q <= 1'b1;
                    left_uop_q   <= l1;
                end
            end
        end
    end

endmodule
