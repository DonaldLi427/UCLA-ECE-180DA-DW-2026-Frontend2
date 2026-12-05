module frontend_top
    import rv32_ooo_pkg::*;
    import fe_pkg::*;
(
    input  logic                    clk_i,
    input  logic                    rst_ni,
    instruction_memory_if.frontend  imem,
    frontend_backend_if.frontend    fb,
    output logic [31:0]             branch_count_o,
    output logic [31:0]             mispredict_count_o,
    output logic                    halted_o
);

    logic redirect;
    assign redirect = fb.branch_resolve_valid && fb.branch_mispredict;

    logic [XLEN-1:0] lookup_pc;
    logic            btb_hit, btb_is_cond, tage_taken;
    logic [XLEN-1:0] btb_target;

    logic          f_valid, f_ready;
    fetch_packet_t f_packet;

    logic          d_in_valid, d_in_ready;
    fetch_packet_t d_in_packet;

    decoded_uop_t   dec0, dec1;
    decode_packet_t d_packet;

    logic           r_in_valid, r_in_ready;
    decode_packet_t r_in_packet;

    logic         alloc_req_0, alloc_req_1, has_space, save_checkpoint;
    phys_reg_t    alloc_pdest_0, alloc_pdest_1;
    logic         ren_valid, ren_ready, ren_lane1_valid;
    renamed_uop_t ren_lane0, ren_lane1;
    phys_reg_t    ren_old0, ren_old1;
    logic         branch_pending, branch_is_cond;
    logic [XLEN-1:0] branch_pc;

    logic        free_valid_0;
    phys_reg_t   free_preg_0;
    free_count_t free_count;
    logic [4:0]  rob_count;

    logic            upd_valid, upd_taken;
    logic [XLEN-1:0] upd_target;

    fetch u_fetch (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .redirect_i(redirect), .redirect_pc_i(fb.branch_result_pc),
        .lookup_pc_o(lookup_pc), .btb_hit_i(btb_hit), .btb_is_cond_i(btb_is_cond),
        .btb_target_i(btb_target), .tage_taken_i(tage_taken),
        .mem_address_o(imem.address), .mem_read_enable_o(imem.read_enable),
        .mem_data_i(imem.data), .mem_error_i(imem.error),
        .out_valid_o(f_valid), .out_ready_i(f_ready), .out_packet_o(f_packet)
    );

    elastic_buffer #(.DATA_WIDTH($bits(fetch_packet_t))) u_fetch_buffer (
        .clk_i(clk_i), .rst_ni(rst_ni), .flush_i(redirect),
        .input_valid_i(f_valid), .input_ready_o(f_ready), .input_data_i(f_packet),
        .output_valid_o(d_in_valid), .output_ready_i(d_in_ready), .output_data_o(d_in_packet)
    );

    decoder u_decoder0 (
        .inst_i(d_in_packet.inst0), .pc_i(d_in_packet.pc),
        .predicted_next_pc_i(d_in_packet.pred_next0), .fetch_error_i(d_in_packet.error[0]),
        .uop_o(dec0)
    );

    decoder u_decoder1 (
        .inst_i(d_in_packet.inst1), .pc_i(d_in_packet.pc + 32'd4),
        .predicted_next_pc_i(d_in_packet.pred_next1), .fetch_error_i(d_in_packet.error[1]),
        .uop_o(dec1)
    );

    assign d_packet.lane0       = dec0;
    assign d_packet.lane1       = dec1;
    assign d_packet.lane1_valid = d_in_packet.lane1_valid;

    elastic_buffer #(.DATA_WIDTH($bits(decode_packet_t))) u_decode_buffer (
        .clk_i(clk_i), .rst_ni(rst_ni), .flush_i(redirect),
        .input_valid_i(d_in_valid), .input_ready_o(d_in_ready), .input_data_i(d_packet),
        .output_valid_o(r_in_valid), .output_ready_i(r_in_ready), .output_data_o(r_in_packet)
    );

    rename u_rename (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .in_valid_i(r_in_valid), .in_ready_o(r_in_ready), .in_packet_i(r_in_packet),
        .alloc_req_0_o(alloc_req_0), .alloc_req_1_o(alloc_req_1),
        .alloc_pdest_0_i(alloc_pdest_0), .alloc_pdest_1_i(alloc_pdest_1),
        .has_space_i(has_space), .save_checkpoint_o(save_checkpoint),
        .branch_resolve_valid_i(fb.branch_resolve_valid), .branch_mispredict_i(fb.branch_mispredict),
        .out_valid_o(ren_valid), .out_ready_i(ren_ready),
        .out_lane0_o(ren_lane0), .out_lane1_o(ren_lane1), .out_lane1_valid_o(ren_lane1_valid),
        .out_old_pdst_0_o(ren_old0), .out_old_pdst_1_o(ren_old1),
        .branch_pending_o(branch_pending), .branch_pc_o(branch_pc), .branch_is_cond_o(branch_is_cond)
    );

    free_list u_free_list (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .alloc_req_0_i(alloc_req_0), .alloc_req_1_i(alloc_req_1),
        .alloc_pdest_0_o(alloc_pdest_0), .alloc_pdest_1_o(alloc_pdest_1), .has_space_o(has_space),
        .free_valid_0_i(free_valid_0), .free_preg_0_i(free_preg_0),
        .save_checkpoint_i(save_checkpoint), .restore_mispredict_i(redirect),
        .count_o(free_count)
    );

    rob u_rob (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .in_valid_i(ren_valid), .in_ready_o(ren_ready),
        .in_lane0_i(ren_lane0), .in_lane1_i(ren_lane1), .in_lane1_valid_i(ren_lane1_valid),
        .in_old_pdst_0_i(ren_old0), .in_old_pdst_1_i(ren_old1),
        .dispatch_count_o(fb.dispatch_count), .dispatch_bundle_o(fb.dispatch_bundle),
        .dispatch_accept_count_i(fb.dispatch_accept_count),
        .completion_valid_0_i(fb.completion_valid_0), .completion_0_i(fb.completion_0),
        .completion_valid_1_i(fb.completion_valid_1), .completion_1_i(fb.completion_1),
        .branch_resolve_valid_i(fb.branch_resolve_valid), .branch_mispredict_i(fb.branch_mispredict),
        .branch_result_tag_i(fb.branch_result_tag),
        .rob_head_tag_o(fb.rob_head_tag), .retire_valid_o(fb.retire_valid), .retire_tag_o(fb.retire_tag),
        .free_valid_0_o(free_valid_0), .free_preg_0_o(free_preg_0),
        .halted_o(halted_o), .count_o(rob_count)
    );

    assign upd_valid  = fb.branch_resolve_valid && branch_pending;
    assign upd_taken  = (fb.branch_result_pc != (branch_pc + 32'd4));
    assign upd_target = fb.branch_result_pc;

    btb u_btb (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .lookup_pc_i(lookup_pc), .hit_o(btb_hit), .is_cond_o(btb_is_cond), .target_o(btb_target),
        .update_valid_i(upd_valid), .update_pc_i(branch_pc), .update_target_i(upd_target),
        .update_taken_i(upd_taken), .update_is_cond_i(branch_is_cond)
    );

    tage u_tage (
        .clk_i(clk_i), .rst_ni(rst_ni),
        .lookup_pc_i(lookup_pc), .taken_o(tage_taken),
        .update_valid_i(upd_valid && branch_is_cond), .update_pc_i(branch_pc), .update_taken_i(upd_taken)
    );

    always_ff @(posedge clk_i) begin
        if (!rst_ni) begin
            branch_count_o     <= '0;
            mispredict_count_o <= '0;
        end else if (fb.branch_resolve_valid) begin
            branch_count_o <= branch_count_o + 32'd1;
            if (fb.branch_mispredict) mispredict_count_o <= mispredict_count_o + 32'd1;
        end
    end

endmodule
