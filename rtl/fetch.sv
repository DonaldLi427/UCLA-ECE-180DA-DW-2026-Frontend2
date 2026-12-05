module fetch
    import rv32_ooo_pkg::*;
    import fe_pkg::*;
(
    input  logic            clk_i,
    input  logic            rst_ni,

    input  logic            redirect_i,
    input  logic [XLEN-1:0] redirect_pc_i,

    output logic [XLEN-1:0] lookup_pc_o,
    input  logic            btb_hit_i,
    input  logic            btb_is_cond_i,
    input  logic [XLEN-1:0] btb_target_i,
    input  logic            tage_taken_i,

    output logic [XLEN-1:0] mem_address_o,
    output logic            mem_read_enable_o,
    input  logic [63:0]     mem_data_i,
    input  logic [1:0]      mem_error_i,

    output logic            out_valid_o,
    input  logic            out_ready_i,
    output fetch_packet_t   out_packet_o
);

    logic [XLEN-1:0] pc_q;
    logic            have_q;
    logic [XLEN-1:0] pair_pc_q;
    logic            pair_taken_q;
    logic [XLEN-1:0] pair_target_q;

    logic            predict_taken;
    logic [XLEN-1:0] next_pc;

    assign lookup_pc_o   = pc_q;
    assign predict_taken = btb_hit_i && (!btb_is_cond_i || tage_taken_i);
    assign next_pc       = predict_taken ? btb_target_i : (pc_q + 32'd8);

    assign mem_address_o     = pc_q;
    assign mem_read_enable_o = !have_q || out_ready_i;

    assign out_valid_o              = have_q;
    assign out_packet_o.pc          = pair_pc_q;
    assign out_packet_o.inst0       = mem_data_i[31:0];
    assign out_packet_o.inst1       = mem_data_i[63:32];
    assign out_packet_o.error       = mem_error_i;
    assign out_packet_o.lane1_valid = !pair_taken_q;
    assign out_packet_o.pred_next0  = pair_taken_q ? pair_target_q : (pair_pc_q + 32'd4);
    assign out_packet_o.pred_next1  = pair_pc_q + 32'd8;

    always_ff @(posedge clk_i) begin
        if (!rst_ni) begin
            pc_q          <= RESET_PC;
            have_q        <= 1'b0;
            pair_pc_q     <= RESET_PC;
            pair_taken_q  <= 1'b0;
            pair_target_q <= '0;
        end else if (redirect_i) begin
            pc_q   <= redirect_pc_i;
            have_q <= 1'b0;
        end else if (mem_read_enable_o) begin
            have_q        <= 1'b1;
            pair_pc_q     <= pc_q;
            pair_taken_q  <= predict_taken;
            pair_target_q <= btb_target_i;
            pc_q          <= next_pc;
        end
    end

endmodule
