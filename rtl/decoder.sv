module decoder
    import rv32_ooo_pkg::*;
(
    input  logic [31:0]     inst_i,
    input  logic [XLEN-1:0] pc_i,
    input  logic [XLEN-1:0] predicted_next_pc_i,
    input  logic            fetch_error_i,
    output decoded_uop_t    uop_o
);

    logic [6:0]  op;
    logic [2:0]  f3;
    logic [6:0]  f7;
    logic [31:0] imm_i, imm_s, imm_b, imm_u, imm_j;

    assign op = inst_i[6:0];
    assign f3 = inst_i[14:12];
    assign f7 = inst_i[31:25];

    assign imm_i = {{20{inst_i[31]}}, inst_i[31:20]};
    assign imm_s = {{20{inst_i[31]}}, inst_i[31:25], inst_i[11:7]};
    assign imm_b = {{19{inst_i[31]}}, inst_i[31], inst_i[7], inst_i[30:25], inst_i[11:8], 1'b0};
    assign imm_u = {inst_i[31:12], 12'b0};
    assign imm_j = {{11{inst_i[31]}}, inst_i[31], inst_i[19:12], inst_i[20], inst_i[30:21], 1'b0};

    always_comb begin
        uop_o                    = '0;
        uop_o.pc                 = pc_i;
        uop_o.instruction        = inst_i;
        uop_o.predicted_next_pc  = predicted_next_pc_i;
        uop_o.rs1                = inst_i[19:15];
        uop_o.rs2                = inst_i[24:20];
        uop_o.rd                 = inst_i[11:7];
        uop_o.uop_class          = UOP_ALU;
        uop_o.alu_op             = ALU_ADD;
        uop_o.operand_a_sel      = OPA_ZERO;
        uop_o.operand_b_sel      = OPB_ZERO;
        uop_o.branch_op          = BR_NONE;
        uop_o.mem_cmd            = MEM_NONE;
        uop_o.mem_size           = MEM_WORD;
        uop_o.csr_cmd            = CSR_NONE;
        uop_o.fetch_error        = fetch_error_i;

        case (op)
            7'b0110011: begin
                uop_o.uses_rs1      = 1'b1;
                uop_o.uses_rs2      = 1'b1;
                uop_o.writes_rd     = 1'b1;
                uop_o.operand_a_sel = OPA_RS1;
                uop_o.operand_b_sel = OPB_RS2;
                case (f3)
                    3'b000: begin
                        if (f7 == 7'b0000000) uop_o.alu_op = ALU_ADD;
                        else if (f7 == 7'b0100000) uop_o.alu_op = ALU_SUB;
                        else uop_o.illegal = 1'b1;
                    end
                    3'b001: uop_o.alu_op = ALU_SLL;
                    3'b010: uop_o.alu_op = ALU_SLT;
                    3'b011: uop_o.alu_op = ALU_SLTU;
                    3'b100: uop_o.alu_op = ALU_XOR;
                    3'b101: begin
                        if (f7 == 7'b0000000) uop_o.alu_op = ALU_SRL;
                        else if (f7 == 7'b0100000) uop_o.alu_op = ALU_SRA;
                        else uop_o.illegal = 1'b1;
                    end
                    3'b110: uop_o.alu_op = ALU_OR;
                    3'b111: uop_o.alu_op = ALU_AND;
                endcase
                if ((f3 != 3'b000) && (f3 != 3'b101) && (f7 != 7'b0000000)) uop_o.illegal = 1'b1;
            end

            7'b0010011: begin
                uop_o.uses_rs1      = 1'b1;
                uop_o.writes_rd     = 1'b1;
                uop_o.operand_a_sel = OPA_RS1;
                uop_o.operand_b_sel = OPB_IMM;
                uop_o.immediate     = imm_i;
                case (f3)
                    3'b000: uop_o.alu_op = ALU_ADD;
                    3'b001: begin
                        uop_o.alu_op = ALU_SLL;
                        if (f7 != 7'b0000000) uop_o.illegal = 1'b1;
                    end
                    3'b010: uop_o.alu_op = ALU_SLT;
                    3'b011: uop_o.alu_op = ALU_SLTU;
                    3'b100: uop_o.alu_op = ALU_XOR;
                    3'b101: begin
                        if (f7 == 7'b0000000) uop_o.alu_op = ALU_SRL;
                        else if (f7 == 7'b0100000) uop_o.alu_op = ALU_SRA;
                        else uop_o.illegal = 1'b1;
                    end
                    3'b110: uop_o.alu_op = ALU_OR;
                    3'b111: uop_o.alu_op = ALU_AND;
                endcase
            end

            7'b0000011: begin
                uop_o.uop_class     = UOP_LOAD;
                uop_o.uses_rs1      = 1'b1;
                uop_o.writes_rd     = 1'b1;
                uop_o.operand_a_sel = OPA_RS1;
                uop_o.operand_b_sel = OPB_IMM;
                uop_o.immediate     = imm_i;
                uop_o.mem_cmd       = MEM_LOAD;
                uop_o.load_unsigned = f3[2];
                case (f3)
                    3'b000, 3'b100: uop_o.mem_size = MEM_BYTE;
                    3'b001, 3'b101: uop_o.mem_size = MEM_HALF;
                    3'b010:         uop_o.mem_size = MEM_WORD;
                    default:        uop_o.illegal  = 1'b1;
                endcase
            end

            7'b0100011: begin
                uop_o.uop_class     = UOP_STORE;
                uop_o.uses_rs1      = 1'b1;
                uop_o.uses_rs2      = 1'b1;
                uop_o.operand_a_sel = OPA_RS1;
                uop_o.operand_b_sel = OPB_IMM;
                uop_o.immediate     = imm_s;
                uop_o.mem_cmd       = MEM_STORE;
                case (f3)
                    3'b000:  uop_o.mem_size = MEM_BYTE;
                    3'b001:  uop_o.mem_size = MEM_HALF;
                    3'b010:  uop_o.mem_size = MEM_WORD;
                    default: uop_o.illegal  = 1'b1;
                endcase
            end

            7'b1100011: begin
                uop_o.uop_class     = UOP_BRANCH;
                uop_o.uses_rs1      = 1'b1;
                uop_o.uses_rs2      = 1'b1;
                uop_o.operand_a_sel = OPA_RS1;
                uop_o.operand_b_sel = OPB_RS2;
                uop_o.alu_op        = ALU_SUB;
                uop_o.immediate     = imm_b;
                case (f3)
                    3'b000:  uop_o.branch_op = BR_BEQ;
                    3'b001:  uop_o.branch_op = BR_BNE;
                    3'b100:  uop_o.branch_op = BR_BLT;
                    3'b101:  uop_o.branch_op = BR_BGE;
                    3'b110:  uop_o.branch_op = BR_BLTU;
                    3'b111:  uop_o.branch_op = BR_BGEU;
                    default: uop_o.illegal   = 1'b1;
                endcase
            end

            7'b1101111: begin
                uop_o.uop_class     = UOP_JUMP;
                uop_o.writes_rd     = 1'b1;
                uop_o.operand_a_sel = OPA_PC;
                uop_o.operand_b_sel = OPB_FOUR;
                uop_o.immediate     = imm_j;
                uop_o.branch_op     = BR_JAL;
            end

            7'b1100111: begin
                uop_o.uop_class     = UOP_JUMP;
                uop_o.uses_rs1      = 1'b1;
                uop_o.writes_rd     = 1'b1;
                uop_o.operand_a_sel = OPA_PC;
                uop_o.operand_b_sel = OPB_FOUR;
                uop_o.immediate     = imm_i;
                uop_o.branch_op     = BR_JALR;
                if (f3 != 3'b000) uop_o.illegal = 1'b1;
            end

            7'b0110111: begin
                uop_o.writes_rd     = 1'b1;
                uop_o.operand_a_sel = OPA_ZERO;
                uop_o.operand_b_sel = OPB_IMM;
                uop_o.immediate     = imm_u;
            end

            7'b0010111: begin
                uop_o.writes_rd     = 1'b1;
                uop_o.operand_a_sel = OPA_PC;
                uop_o.operand_b_sel = OPB_IMM;
                uop_o.immediate     = imm_u;
            end

            7'b0001111: begin
                uop_o.rd = 5'd0;
            end

            7'b1110011: begin
                uop_o.uop_class          = UOP_CSR;
                uop_o.writes_rd          = 1'b1;
                uop_o.csr_address        = inst_i[31:20];
                uop_o.csr_immediate      = inst_i[19:15];
                uop_o.csr_uses_immediate = f3[2];
                uop_o.uses_rs1           = !f3[2];
                case (f3[1:0])
                    2'b01:   uop_o.csr_cmd = CSR_RW;
                    2'b10:   uop_o.csr_cmd = CSR_RS;
                    2'b11:   uop_o.csr_cmd = CSR_RC;
                    default: uop_o.illegal = 1'b1;
                endcase
            end

            default: uop_o.illegal = 1'b1;
        endcase

        if (uop_o.illegal || fetch_error_i) begin
            uop_o.uop_class = UOP_INVALID;
            uop_o.writes_rd = 1'b0;
            uop_o.uses_rs1  = 1'b0;
            uop_o.uses_rs2  = 1'b0;
            uop_o.branch_op = BR_NONE;
            uop_o.mem_cmd   = MEM_NONE;
            uop_o.csr_cmd   = CSR_NONE;
        end

        if (uop_o.rd == 5'd0) uop_o.writes_rd = 1'b0;
        if (!uop_o.uses_rs1) uop_o.rs1 = 5'd0;
        if (!uop_o.uses_rs2) uop_o.rs2 = 5'd0;
    end

endmodule
