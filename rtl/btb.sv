module btb
    import rv32_ooo_pkg::*;
(
    input  logic            clk_i,
    input  logic            rst_ni,

    input  logic [XLEN-1:0] lookup_pc_i,
    output logic            hit_o,
    output logic            is_cond_o,
    output logic [XLEN-1:0] target_o,

    input  logic            update_valid_i,
    input  logic [XLEN-1:0] update_pc_i,
    input  logic [XLEN-1:0] update_target_i,
    input  logic            update_taken_i,
    input  logic            update_is_cond_i
);

    logic            valid_q [0:31];
    logic [24:0]     tag_q   [0:31];
    logic [XLEN-1:0] target_q[0:31];
    logic            cond_q  [0:31];

    logic [4:0] lookup_idx;
    logic [4:0] update_idx;
    integer i;

    assign lookup_idx = lookup_pc_i[6:2];
    assign update_idx = update_pc_i[6:2];

    assign hit_o     = valid_q[lookup_idx] && (tag_q[lookup_idx] == lookup_pc_i[31:7]);
    assign is_cond_o = cond_q[lookup_idx];
    assign target_o  = target_q[lookup_idx];

    always_ff @(posedge clk_i) begin
        if (!rst_ni) begin
            for (i = 0; i < 32; i = i + 1) valid_q[i] <= 1'b0;
        end else if (update_valid_i && update_taken_i) begin
            valid_q[update_idx]  <= 1'b1;
            tag_q[update_idx]    <= update_pc_i[31:7];
            target_q[update_idx] <= update_target_i;
            cond_q[update_idx]   <= update_is_cond_i;
        end
    end

endmodule
