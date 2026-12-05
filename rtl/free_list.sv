module free_list
    import rv32_ooo_pkg::*;
(
    input  logic        clk_i,
    input  logic        rst_ni,

    input  logic        alloc_req_0_i,
    input  logic        alloc_req_1_i,
    output phys_reg_t   alloc_pdest_0_o,
    output phys_reg_t   alloc_pdest_1_o,
    output logic        has_space_o,

    input  logic        free_valid_0_i,
    input  phys_reg_t   free_preg_0_i,

    input  logic        save_checkpoint_i,
    input  logic        restore_mispredict_i,

    output free_count_t count_o
);

    phys_reg_t   fifo_mem [0:63];
    logic [5:0]  head_q, tail_q;
    logic [5:0]  head_ckpt_q, tail_ckpt_q;
    free_count_t count_q, count_ckpt_q;

    logic [1:0]  total_req;
    logic [1:0]  granted_count;
    logic [5:0]  head_next, tail_next;
    free_count_t count_next;
    logic [5:0]  write_index;
    integer i;

    assign total_req     = {1'b0, alloc_req_0_i} + {1'b0, alloc_req_1_i};
    assign has_space_o   = (count_q >= free_count_t'(total_req));
    assign granted_count = has_space_o ? total_req : 2'd0;

    assign alloc_pdest_0_o = fifo_mem[head_q];
    assign alloc_pdest_1_o = alloc_req_0_i ? fifo_mem[head_q + 6'd1] : fifo_mem[head_q];

    assign head_next   = head_q + 6'(granted_count);
    assign tail_next   = tail_q + 6'(free_valid_0_i);
    assign count_next  = count_q + free_count_t'(free_valid_0_i) - free_count_t'(granted_count);
    assign write_index = restore_mispredict_i ? tail_ckpt_q : tail_q;
    assign count_o     = count_q;

    always_ff @(posedge clk_i) begin
        if (!rst_ni) begin
            for (i = 0; i < 64; i = i + 1) begin
                if (i < 32) fifo_mem[i] <= phys_reg_t'(i + 32);
                else fifo_mem[i] <= '0;
            end
            head_q       <= 6'd0;
            tail_q       <= 6'd32;
            count_q      <= free_count_t'(32);
            head_ckpt_q  <= 6'd0;
            tail_ckpt_q  <= 6'd32;
            count_ckpt_q <= free_count_t'(32);
        end else begin
            if (free_valid_0_i) fifo_mem[write_index] <= free_preg_0_i;

            if (restore_mispredict_i) begin
                head_q       <= head_ckpt_q;
                tail_q       <= tail_ckpt_q + 6'(free_valid_0_i);
                count_q      <= count_ckpt_q + free_count_t'(free_valid_0_i);
                tail_ckpt_q  <= tail_ckpt_q + 6'(free_valid_0_i);
                count_ckpt_q <= count_ckpt_q + free_count_t'(free_valid_0_i);
            end else begin
                head_q  <= head_next;
                tail_q  <= tail_next;
                count_q <= count_next;
                if (save_checkpoint_i) begin
                    head_ckpt_q  <= head_next;
                    tail_ckpt_q  <= tail_next;
                    count_ckpt_q <= count_next;
                end else if (free_valid_0_i) begin
                    tail_ckpt_q  <= tail_ckpt_q + 6'd1;
                    count_ckpt_q <= count_ckpt_q + free_count_t'(1);
                end
            end
        end
    end

endmodule
