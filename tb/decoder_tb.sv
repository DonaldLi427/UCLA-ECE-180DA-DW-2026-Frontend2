module decoder_tb;

    import rv32_ooo_pkg::*;

    logic [31:0]  inst;
    decoded_uop_t uop;

    logic [31:0] v_inst  [0:41];
    integer      v_class [0:41];
    logic        v_wr    [0:41];
    logic        v_ill   [0:41];
    logic [31:0] v_imm   [0:41];
    integer      v_alu   [0:41];
    integer      v_rd    [0:41];
    integer      v_rs1   [0:41];
    integer      v_rs2   [0:41];
    integer      v_br    [0:41];

    integer error_count;
    integer n;

    decoder dut (
        .inst_i(inst), .pc_i(32'h100), .predicted_next_pc_i(32'h104), .fetch_error_i(1'b0), .uop_o(uop)
    );

    task automatic check(input integer k, input string name, input logic [31:0] got, input logic [31:0] exp);
        if (got !== exp) begin
            error_count = error_count + 1;
            $display("FAIL vector %0d %s: got %h expected %h", k, name, got, exp);
        end
    endtask

    initial begin
        v_inst[0] = 32'h00128333; v_class[0] = 1; v_wr[0] = 1; v_ill[0] = 0; v_imm[0] = 32'h00000000; v_alu[0] = 0; v_rd[0] = 6; v_rs1[0] = 5; v_rs2[0] = 1; v_br[0] = 0;
        v_inst[1] = 32'h403103b3; v_class[1] = 1; v_wr[1] = 1; v_ill[1] = 0; v_imm[1] = 32'h00000000; v_alu[1] = 1; v_rd[1] = 7; v_rs1[1] = 2; v_rs2[1] = 3; v_br[1] = 0;
        v_inst[2] = 32'h003113b3; v_class[2] = 1; v_wr[2] = 1; v_ill[2] = 0; v_imm[2] = 32'h00000000; v_alu[2] = 2; v_rd[2] = 7; v_rs1[2] = 2; v_rs2[2] = 3; v_br[2] = 0;
        v_inst[3] = 32'h003123b3; v_class[3] = 1; v_wr[3] = 1; v_ill[3] = 0; v_imm[3] = 32'h00000000; v_alu[3] = 3; v_rd[3] = 7; v_rs1[3] = 2; v_rs2[3] = 3; v_br[3] = 0;
        v_inst[4] = 32'h003133b3; v_class[4] = 1; v_wr[4] = 1; v_ill[4] = 0; v_imm[4] = 32'h00000000; v_alu[4] = 4; v_rd[4] = 7; v_rs1[4] = 2; v_rs2[4] = 3; v_br[4] = 0;
        v_inst[5] = 32'h003143b3; v_class[5] = 1; v_wr[5] = 1; v_ill[5] = 0; v_imm[5] = 32'h00000000; v_alu[5] = 5; v_rd[5] = 7; v_rs1[5] = 2; v_rs2[5] = 3; v_br[5] = 0;
        v_inst[6] = 32'h003153b3; v_class[6] = 1; v_wr[6] = 1; v_ill[6] = 0; v_imm[6] = 32'h00000000; v_alu[6] = 6; v_rd[6] = 7; v_rs1[6] = 2; v_rs2[6] = 3; v_br[6] = 0;
        v_inst[7] = 32'h403153b3; v_class[7] = 1; v_wr[7] = 1; v_ill[7] = 0; v_imm[7] = 32'h00000000; v_alu[7] = 7; v_rd[7] = 7; v_rs1[7] = 2; v_rs2[7] = 3; v_br[7] = 0;
        v_inst[8] = 32'h003163b3; v_class[8] = 1; v_wr[8] = 1; v_ill[8] = 0; v_imm[8] = 32'h00000000; v_alu[8] = 8; v_rd[8] = 7; v_rs1[8] = 2; v_rs2[8] = 3; v_br[8] = 0;
        v_inst[9] = 32'h003173b3; v_class[9] = 1; v_wr[9] = 1; v_ill[9] = 0; v_imm[9] = 32'h00000000; v_alu[9] = 9; v_rd[9] = 7; v_rs1[9] = 2; v_rs2[9] = 3; v_br[9] = 0;
        v_inst[10] = 32'hffb10413; v_class[10] = 1; v_wr[10] = 1; v_ill[10] = 0; v_imm[10] = 32'hfffffffb; v_alu[10] = 0; v_rd[10] = 8; v_rs1[10] = 2; v_rs2[10] = 0; v_br[10] = 0;
        v_inst[11] = 32'h06412413; v_class[11] = 1; v_wr[11] = 1; v_ill[11] = 0; v_imm[11] = 32'h00000064; v_alu[11] = 3; v_rd[11] = 8; v_rs1[11] = 2; v_rs2[11] = 0; v_br[11] = 0;
        v_inst[12] = 32'h00713413; v_class[12] = 1; v_wr[12] = 1; v_ill[12] = 0; v_imm[12] = 32'h00000007; v_alu[12] = 4; v_rd[12] = 8; v_rs1[12] = 2; v_rs2[12] = 0; v_br[12] = 0;
        v_inst[13] = 32'hfff14413; v_class[13] = 1; v_wr[13] = 1; v_ill[13] = 0; v_imm[13] = 32'hffffffff; v_alu[13] = 5; v_rd[13] = 8; v_rs1[13] = 2; v_rs2[13] = 0; v_br[13] = 0;
        v_inst[14] = 32'h05516413; v_class[14] = 1; v_wr[14] = 1; v_ill[14] = 0; v_imm[14] = 32'h00000055; v_alu[14] = 8; v_rd[14] = 8; v_rs1[14] = 2; v_rs2[14] = 0; v_br[14] = 0;
        v_inst[15] = 32'h00f17413; v_class[15] = 1; v_wr[15] = 1; v_ill[15] = 0; v_imm[15] = 32'h0000000f; v_alu[15] = 9; v_rd[15] = 8; v_rs1[15] = 2; v_rs2[15] = 0; v_br[15] = 0;
        v_inst[16] = 32'h00311413; v_class[16] = 1; v_wr[16] = 1; v_ill[16] = 0; v_imm[16] = 32'h00000003; v_alu[16] = 2; v_rd[16] = 8; v_rs1[16] = 2; v_rs2[16] = 0; v_br[16] = 0;
        v_inst[17] = 32'h00415413; v_class[17] = 1; v_wr[17] = 1; v_ill[17] = 0; v_imm[17] = 32'h00000004; v_alu[17] = 6; v_rd[17] = 8; v_rs1[17] = 2; v_rs2[17] = 0; v_br[17] = 0;
        v_inst[18] = 32'h40515413; v_class[18] = 1; v_wr[18] = 1; v_ill[18] = 0; v_imm[18] = 32'h00000405; v_alu[18] = 7; v_rd[18] = 8; v_rs1[18] = 2; v_rs2[18] = 0; v_br[18] = 0;
        v_inst[19] = 32'h00810203; v_class[19] = 4; v_wr[19] = 1; v_ill[19] = 0; v_imm[19] = 32'h00000008; v_alu[19] = 0; v_rd[19] = 4; v_rs1[19] = 2; v_rs2[19] = 0; v_br[19] = 0;
        v_inst[20] = 32'h00811203; v_class[20] = 4; v_wr[20] = 1; v_ill[20] = 0; v_imm[20] = 32'h00000008; v_alu[20] = 0; v_rd[20] = 4; v_rs1[20] = 2; v_rs2[20] = 0; v_br[20] = 0;
        v_inst[21] = 32'h00812203; v_class[21] = 4; v_wr[21] = 1; v_ill[21] = 0; v_imm[21] = 32'h00000008; v_alu[21] = 0; v_rd[21] = 4; v_rs1[21] = 2; v_rs2[21] = 0; v_br[21] = 0;
        v_inst[22] = 32'h00814203; v_class[22] = 4; v_wr[22] = 1; v_ill[22] = 0; v_imm[22] = 32'h00000008; v_alu[22] = 0; v_rd[22] = 4; v_rs1[22] = 2; v_rs2[22] = 0; v_br[22] = 0;
        v_inst[23] = 32'h00815203; v_class[23] = 4; v_wr[23] = 1; v_ill[23] = 0; v_imm[23] = 32'h00000008; v_alu[23] = 0; v_rd[23] = 4; v_rs1[23] = 2; v_rs2[23] = 0; v_br[23] = 0;
        v_inst[24] = 32'hfe518e23; v_class[24] = 5; v_wr[24] = 0; v_ill[24] = 0; v_imm[24] = 32'hfffffffc; v_alu[24] = 0; v_rd[24] = 28; v_rs1[24] = 3; v_rs2[24] = 5; v_br[24] = 0;
        v_inst[25] = 32'hfe519e23; v_class[25] = 5; v_wr[25] = 0; v_ill[25] = 0; v_imm[25] = 32'hfffffffc; v_alu[25] = 0; v_rd[25] = 28; v_rs1[25] = 3; v_rs2[25] = 5; v_br[25] = 0;
        v_inst[26] = 32'hfe51ae23; v_class[26] = 5; v_wr[26] = 0; v_ill[26] = 0; v_imm[26] = 32'hfffffffc; v_alu[26] = 0; v_rd[26] = 28; v_rs1[26] = 3; v_rs2[26] = 5; v_br[26] = 0;
        v_inst[27] = 32'hfe2088e3; v_class[27] = 2; v_wr[27] = 0; v_ill[27] = 0; v_imm[27] = 32'hfffffff0; v_alu[27] = 1; v_rd[27] = 17; v_rs1[27] = 1; v_rs2[27] = 2; v_br[27] = 1;
        v_inst[28] = 32'hfe2098e3; v_class[28] = 2; v_wr[28] = 0; v_ill[28] = 0; v_imm[28] = 32'hfffffff0; v_alu[28] = 1; v_rd[28] = 17; v_rs1[28] = 1; v_rs2[28] = 2; v_br[28] = 2;
        v_inst[29] = 32'hfe20c8e3; v_class[29] = 2; v_wr[29] = 0; v_ill[29] = 0; v_imm[29] = 32'hfffffff0; v_alu[29] = 1; v_rd[29] = 17; v_rs1[29] = 1; v_rs2[29] = 2; v_br[29] = 3;
        v_inst[30] = 32'hfe20d8e3; v_class[30] = 2; v_wr[30] = 0; v_ill[30] = 0; v_imm[30] = 32'hfffffff0; v_alu[30] = 1; v_rd[30] = 17; v_rs1[30] = 1; v_rs2[30] = 2; v_br[30] = 4;
        v_inst[31] = 32'hfe20e8e3; v_class[31] = 2; v_wr[31] = 0; v_ill[31] = 0; v_imm[31] = 32'hfffffff0; v_alu[31] = 1; v_rd[31] = 17; v_rs1[31] = 1; v_rs2[31] = 2; v_br[31] = 5;
        v_inst[32] = 32'hfe20f8e3; v_class[32] = 2; v_wr[32] = 0; v_ill[32] = 0; v_imm[32] = 32'hfffffff0; v_alu[32] = 1; v_rd[32] = 17; v_rs1[32] = 1; v_rs2[32] = 2; v_br[32] = 6;
        v_inst[33] = 32'h001000ef; v_class[33] = 3; v_wr[33] = 1; v_ill[33] = 0; v_imm[33] = 32'h00000800; v_alu[33] = 0; v_rd[33] = 1; v_rs1[33] = 0; v_rs2[33] = 0; v_br[33] = 7;
        v_inst[34] = 32'h00408067; v_class[34] = 3; v_wr[34] = 0; v_ill[34] = 0; v_imm[34] = 32'h00000004; v_alu[34] = 0; v_rd[34] = 0; v_rs1[34] = 1; v_rs2[34] = 0; v_br[34] = 8;
        v_inst[35] = 32'h123454b7; v_class[35] = 1; v_wr[35] = 1; v_ill[35] = 0; v_imm[35] = 32'h12345000; v_alu[35] = 0; v_rd[35] = 9; v_rs1[35] = 0; v_rs2[35] = 0; v_br[35] = 0;
        v_inst[36] = 32'h00001517; v_class[36] = 1; v_wr[36] = 1; v_ill[36] = 0; v_imm[36] = 32'h00001000; v_alu[36] = 0; v_rd[36] = 10; v_rs1[36] = 0; v_rs2[36] = 0; v_br[36] = 0;
        v_inst[37] = 32'h300115f3; v_class[37] = 6; v_wr[37] = 1; v_ill[37] = 0; v_imm[37] = 32'h00000000; v_alu[37] = 0; v_rd[37] = 11; v_rs1[37] = 2; v_rs2[37] = 0; v_br[37] = 0;
        v_inst[38] = 32'h3051a673; v_class[38] = 6; v_wr[38] = 1; v_ill[38] = 0; v_imm[38] = 32'h00000000; v_alu[38] = 0; v_rd[38] = 12; v_rs1[38] = 3; v_rs2[38] = 0; v_br[38] = 0;
        v_inst[39] = 32'h00000073; v_class[39] = 0; v_wr[39] = 0; v_ill[39] = 1; v_imm[39] = 32'h00000000; v_alu[39] = 0; v_rd[39] = 0; v_rs1[39] = 0; v_rs2[39] = 0; v_br[39] = 0;
        v_inst[40] = 32'h00208033; v_class[40] = 1; v_wr[40] = 0; v_ill[40] = 0; v_imm[40] = 32'h00000000; v_alu[40] = 0; v_rd[40] = 0; v_rs1[40] = 1; v_rs2[40] = 2; v_br[40] = 0;
        v_inst[41] = 32'h0000007f; v_class[41] = 0; v_wr[41] = 0; v_ill[41] = 1; v_imm[41] = 32'h00000000; v_alu[41] = 0; v_rd[41] = 0; v_rs1[41] = 0; v_rs2[41] = 0; v_br[41] = 0;
        error_count = 0;

        for (n = 0; n < 42; n = n + 1) begin
            inst = v_inst[n];
            #1;
            check(n, "uop_class", 32'(uop.uop_class), v_class[n]);
            check(n, "writes_rd", 32'(uop.writes_rd), 32'(v_wr[n]));
            check(n, "illegal", 32'(uop.illegal), 32'(v_ill[n]));
            check(n, "alu_op", 32'(uop.alu_op), v_alu[n]);
            check(n, "rd", 32'(uop.rd), v_rd[n]);
            check(n, "rs1", 32'(uop.rs1), v_rs1[n]);
            check(n, "rs2", 32'(uop.rs2), v_rs2[n]);
            check(n, "branch_op", 32'(uop.branch_op), v_br[n]);
            if (!v_ill[n]) check(n, "immediate", uop.immediate, v_imm[n]);
            check(n, "pc passed through", uop.pc, 32'h100);
            if (uop.writes_rd && uop.rd == 5'd0) begin
                error_count = error_count + 1;
                $display("FAIL vector %0d: write to x0", n);
            end
            if (uop.illegal && (uop.writes_rd || uop.uses_rs1 || uop.uses_rs2)) begin
                error_count = error_count + 1;
                $display("FAIL vector %0d: illegal instruction not gated", n);
            end
        end

        inst = 32'h00128333;
        #1;
        check(99, "add operand a", 32'(uop.operand_a_sel), 32'(OPA_RS1));
        check(99, "add operand b", 32'(uop.operand_b_sel), 32'(OPB_RS2));
        inst = 32'h00001517;
        #1;
        check(99, "auipc operand a", 32'(uop.operand_a_sel), 32'(OPA_PC));
        inst = 32'h001000ef;
        #1;
        check(99, "jal link operand b", 32'(uop.operand_b_sel), 32'(OPB_FOUR));
        inst = 32'h00812203;
        #1;
        check(99, "lw mem_cmd", 32'(uop.mem_cmd), 32'(MEM_LOAD));
        check(99, "lw mem_size", 32'(uop.mem_size), 32'(MEM_WORD));
        inst = 32'h30011573;
        #1;
        check(99, "csrrw csr_cmd", 32'(uop.csr_cmd), 32'(CSR_RW));
        check(99, "csrrw address", 32'(uop.csr_address), 32'h300);

        if (error_count == 0) $display("decoder_tb PASS: 42 vectors, error_count = 0");
        else $display("decoder_tb FAIL: 42 vectors, error_count = %0d", error_count);
        $finish;
    end

endmodule
