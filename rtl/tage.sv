module tage
    import rv32_ooo_pkg::*;
(
    input  logic            clk_i,
    input  logic            rst_ni,

    input  logic [XLEN-1:0] lookup_pc_i,
    output logic            taken_o,

    input  logic            update_valid_i,
    input  logic [XLEN-1:0] update_pc_i,
    input  logic            update_taken_i
);

    logic [1:0]  base_q   [0:255];
    logic        t1_valid [0:63];
    logic [3:0]  t1_tag   [0:63];
    logic [1:0]  t1_ctr   [0:63];
    logic        t1_u     [0:63];
    logic        t2_valid [0:63];
    logic [3:0]  t2_tag   [0:63];
    logic [1:0]  t2_ctr   [0:63];
    logic        t2_u     [0:63];

    logic [15:0] ghr_q;
    logic [5:0]  h1, h2;
    integer i;

    logic [7:0] p_idx0;
    logic [5:0] p_idx1, p_idx2;
    logic [3:0] p_tag1, p_tag2;
    logic       p_hit1, p_hit2;

    logic [7:0] u_idx0;
    logic [5:0] u_idx1, u_idx2;
    logic [3:0] u_tag1, u_tag2;
    logic       u_hit1, u_hit2;
    logic [1:0] u_provider;
    logic       u_pred;

    assign h1 = ghr_q[5:0] ^ {4'b0000, ghr_q[7:6]};
    assign h2 = ghr_q[5:0] ^ ghr_q[11:6] ^ {2'b00, ghr_q[15:12]};

    assign p_idx0 = lookup_pc_i[9:2];
    assign p_idx1 = lookup_pc_i[7:2] ^ h1;
    assign p_idx2 = lookup_pc_i[7:2] ^ h2;
    assign p_tag1 = lookup_pc_i[11:8] ^ ghr_q[3:0];
    assign p_tag2 = lookup_pc_i[11:8] ^ ghr_q[7:4] ^ ghr_q[15:12];
    assign p_hit1 = t1_valid[p_idx1] && (t1_tag[p_idx1] == p_tag1);
    assign p_hit2 = t2_valid[p_idx2] && (t2_tag[p_idx2] == p_tag2);

    assign u_idx0 = update_pc_i[9:2];
    assign u_idx1 = update_pc_i[7:2] ^ h1;
    assign u_idx2 = update_pc_i[7:2] ^ h2;
    assign u_tag1 = update_pc_i[11:8] ^ ghr_q[3:0];
    assign u_tag2 = update_pc_i[11:8] ^ ghr_q[7:4] ^ ghr_q[15:12];
    assign u_hit1 = t1_valid[u_idx1] && (t1_tag[u_idx1] == u_tag1);
    assign u_hit2 = t2_valid[u_idx2] && (t2_tag[u_idx2] == u_tag2);

    always_comb begin
        if (p_hit2)      taken_o = t2_ctr[p_idx2][1];
        else if (p_hit1) taken_o = t1_ctr[p_idx1][1];
        else             taken_o = base_q[p_idx0][1];

        if (u_hit2) begin
            u_provider = 2'd2;
            u_pred     = t2_ctr[u_idx2][1];
        end else if (u_hit1) begin
            u_provider = 2'd1;
            u_pred     = t1_ctr[u_idx1][1];
        end else begin
            u_provider = 2'd0;
            u_pred     = base_q[u_idx0][1];
        end
    end

    always_ff @(posedge clk_i) begin
        if (!rst_ni) begin
            ghr_q <= '0;
            for (i = 0; i < 64; i = i + 1) begin
                base_q[i]       <= 2'b01;
                base_q[i + 64]  <= 2'b01;
                base_q[i + 128] <= 2'b01;
                base_q[i + 192] <= 2'b01;
                t1_valid[i] <= 1'b0;
                t1_u[i]     <= 1'b0;
                t2_valid[i] <= 1'b0;
                t2_u[i]     <= 1'b0;
            end
        end else if (update_valid_i) begin
            ghr_q <= {ghr_q[14:0], update_taken_i};

            if (u_provider == 2'd0) begin
                if (update_taken_i && base_q[u_idx0] != 2'b11) base_q[u_idx0] <= base_q[u_idx0] + 2'd1;
                if (!update_taken_i && base_q[u_idx0] != 2'b00) base_q[u_idx0] <= base_q[u_idx0] - 2'd1;
            end else if (u_provider == 2'd1) begin
                if (update_taken_i && t1_ctr[u_idx1] != 2'b11) t1_ctr[u_idx1] <= t1_ctr[u_idx1] + 2'd1;
                if (!update_taken_i && t1_ctr[u_idx1] != 2'b00) t1_ctr[u_idx1] <= t1_ctr[u_idx1] - 2'd1;
                if (u_pred == update_taken_i) t1_u[u_idx1] <= 1'b1;
            end else begin
                if (update_taken_i && t2_ctr[u_idx2] != 2'b11) t2_ctr[u_idx2] <= t2_ctr[u_idx2] + 2'd1;
                if (!update_taken_i && t2_ctr[u_idx2] != 2'b00) t2_ctr[u_idx2] <= t2_ctr[u_idx2] - 2'd1;
                if (u_pred == update_taken_i) t2_u[u_idx2] <= 1'b1;
            end

            if (u_pred != update_taken_i) begin
                if (u_provider == 2'd0) begin
                    if (!t1_u[u_idx1]) begin
                        t1_valid[u_idx1] <= 1'b1;
                        t1_tag[u_idx1]   <= u_tag1;
                        t1_ctr[u_idx1]   <= update_taken_i ? 2'b10 : 2'b01;
                    end else begin
                        t1_u[u_idx1] <= 1'b0;
                    end
                end else if (u_provider == 2'd1) begin
                    if (!t2_u[u_idx2]) begin
                        t2_valid[u_idx2] <= 1'b1;
                        t2_tag[u_idx2]   <= u_tag2;
                        t2_ctr[u_idx2]   <= update_taken_i ? 2'b10 : 2'b01;
                    end else begin
                        t2_u[u_idx2] <= 1'b0;
                    end
                end
            end
        end
    end

endmodule
