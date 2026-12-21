`timescale 1ns/1ps

module tb_riscv_core;
    import riscv_pkg::*;

    logic        clk = 1'b0;
    logic        rst_n = 1'b0;

    logic        imem_req_valid, imem_ready;
    logic [31:0] imem_addr, imem_rdata;
    logic        dmem_req_valid, dmem_we, dmem_ready;
    logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    logic [3:0]  dmem_wstrb;

    logic        dbg_retire_valid;
    logic [31:0] dbg_retire_pc, dbg_retire_wdata;
    logic [4:0]  dbg_retire_rd;

    always #5 clk = ~clk;

    logic [31:0] imem [0:255];
    logic [31:0] dmem [0:255];

    assign imem_ready = 1'b1;
    assign imem_rdata = imem[imem_addr[9:2]];

    logic dmem_wait;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            dmem_wait <= 1'b0;
        else if (dmem_req_valid)
            dmem_wait <= ~dmem_wait;
        else
            dmem_wait <= 1'b0;
    end

    assign dmem_ready = dmem_wait;
    assign dmem_rdata = dmem[dmem_addr[9:2]];

    always_ff @(posedge clk) begin
        if (dmem_req_valid && dmem_we && dmem_ready) begin
            if (dmem_wstrb[0]) dmem[dmem_addr[9:2]][7:0]   <= dmem_wdata[7:0];
            if (dmem_wstrb[1]) dmem[dmem_addr[9:2]][15:8]  <= dmem_wdata[15:8];
            if (dmem_wstrb[2]) dmem[dmem_addr[9:2]][23:16] <= dmem_wdata[23:16];
            if (dmem_wstrb[3]) dmem[dmem_addr[9:2]][31:24] <= dmem_wdata[31:24];
        end
    end

    riscv_core u_dut (
        .clk              (clk),
        .rst_n            (rst_n),
        .imem_req_valid   (imem_req_valid),
        .imem_addr        (imem_addr),
        .imem_rdata       (imem_rdata),
        .imem_ready       (imem_ready),
        .dmem_req_valid   (dmem_req_valid),
        .dmem_we          (dmem_we),
        .dmem_addr        (dmem_addr),
        .dmem_wdata       (dmem_wdata),
        .dmem_wstrb       (dmem_wstrb),
        .dmem_rdata       (dmem_rdata),
        .dmem_ready       (dmem_ready),
        .dbg_retire_valid (dbg_retire_valid),
        .dbg_retire_pc    (dbg_retire_pc),
        .dbg_retire_rd    (dbg_retire_rd),
        .dbg_retire_wdata (dbg_retire_wdata)
    );

    function automatic logic [31:0] enc_r(logic [6:0] f7, logic [4:0] rs2, logic [4:0] rs1, logic [2:0] f3, logic [4:0] rd);
        return {f7, rs2, rs1, f3, rd, OP_REG};
    endfunction

    function automatic logic [31:0] enc_i(int imm, logic [4:0] rs1, logic [2:0] f3, logic [4:0] rd, logic [6:0] op);
        logic [11:0] i12 = imm[11:0];
        return {i12, rs1, f3, rd, op};
    endfunction

    function automatic logic [31:0] enc_s(int imm, logic [4:0] rs2, logic [4:0] rs1, logic [2:0] f3);
        logic [11:0] i12 = imm[11:0];
        return {i12[11:5], rs2, rs1, f3, i12[4:0], OP_STORE};
    endfunction

    function automatic logic [31:0] enc_b(int imm, logic [4:0] rs2, logic [4:0] rs1, logic [2:0] f3);
        logic [12:0] i13 = imm[12:0];
        return {i13[12], i13[10:5], rs2, rs1, f3, i13[4:1], i13[11], OP_BRANCH};
    endfunction

    function automatic logic [31:0] enc_j(int imm, logic [4:0] rd);
        logic [20:0] i21 = imm[20:0];
        return {i21[20], i21[10:1], i21[11], i21[19:12], rd, OP_JAL};
    endfunction

    function automatic logic [31:0] enc_csr(logic [11:0] csr, logic [4:0] rs1, logic [2:0] f3, logic [4:0] rd);
        return {csr, rs1, f3, rd, OP_SYSTEM};
    endfunction

    logic [31:0] shadow_regs [0:31];
    int          cycles = 0;
    int          retired = 0;
    int          errors = 0;

    task automatic check_reg(input int r, input logic [31:0] expected, input string test_name);
        if (shadow_regs[r] !== expected) begin
            $display("[FAIL] %s: x%0d = 0x%08h (expected 0x%08h)", test_name, r, shadow_regs[r], expected);
            errors++;
        end else begin
            $display("[PASS] %s: x%0d = %0d (0x%08h)", test_name, r, $signed(shadow_regs[r]), shadow_regs[r]);
        end
    endtask

    always_ff @(posedge clk) begin
        if (rst_n) begin
            cycles++;
            if (dbg_retire_valid) begin
                retired++;
                if (dbg_retire_rd != 5'd0)
                    shadow_regs[dbg_retire_rd] <= dbg_retire_wdata;
            end
        end
    end

    initial begin
        $dumpfile("riscv_core.vcd");
        $dumpvars(0, tb_riscv_core);

        for (int i = 0; i < 256; i++) begin
            imem[i] = 32'h0000_0013;
            dmem[i] = 32'd0;
        end
        for (int i = 0; i < 32; i++) shadow_regs[i] = 32'd0;

        // Test 1: EX->EX, MEM->EX, WB->EX Forwarding
        imem[0]  = enc_i(10, 0, 3'b000, 1, OP_IMM);
        imem[1]  = enc_i(5,  1, 3'b000, 2, OP_IMM);
        imem[2]  = enc_r(7'h00, 2, 1, 3'b000, 3);
        imem[3]  = enc_r(7'h20, 1, 3, 3'b000, 4);

        // Test 2: Sub-word SB/SH/LB/LBU/LH + Load-Use Stall
        imem[4]  = enc_i(-5, 0, 3'b000, 5, OP_IMM);
        imem[5]  = enc_s(1,  5, 0, 3'b000);
        imem[6]  = enc_i(1,  0, 3'b000, 6, OP_LOAD);
        imem[7]  = enc_i(10, 6, 3'b000, 7, OP_IMM);
        imem[8]  = enc_i(1,  0, 3'b100, 8, OP_LOAD);
        imem[9]  = enc_i(12'h123, 0, 3'b000, 9, OP_IMM);
        imem[10] = enc_s(2,  9, 0, 3'b001);
        imem[11] = enc_i(2,  0, 3'b001, 10, OP_LOAD);

        // Test 3: Loop with Branch Flushes (sum 1..5 = 15)
        imem[12] = enc_i(0,  0, 3'b000, 11, OP_IMM);
        imem[13] = enc_i(1,  0, 3'b000, 12, OP_IMM);
        imem[14] = enc_i(6,  0, 3'b000, 13, OP_IMM);
        imem[15] = enc_r(7'h00, 12, 11, 3'b000, 11);
        imem[16] = enc_i(1, 12, 3'b000, 12, OP_IMM);
        imem[17] = enc_b(-8, 13, 12, 3'b100);

        // Test 4: Subroutine Call & Return (JAL / JALR)
        imem[18] = enc_j(24, 1);
        imem[19] = enc_i(0, 14, 3'b000, 15, OP_IMM);

        // Test 5: CSR & Precise Trap (ECALL -> Trap Handler -> MRET)
        imem[20] = enc_i(32'h68, 0, 3'b000, 16, OP_IMM);
        imem[21] = enc_csr(CSR_MTVEC, 16, 3'b001, 0);
        imem[22] = 32'h0000_0073;
        imem[23] = enc_j(0, 0);

        // Subroutine @ 0x60
        imem[24] = enc_i(42, 0, 3'b000, 14, OP_IMM);
        imem[25] = enc_i(0,  1, 3'b000, 0, OP_JALR);

        // Trap Handler @ 0x68
        imem[26] = enc_csr(CSR_MCAUSE,   0, 3'b010, 17);
        imem[27] = enc_csr(CSR_MEPC,     0, 3'b010, 18);
        imem[28] = enc_i(4, 18, 3'b000, 18, OP_IMM);
        imem[29] = enc_csr(CSR_MEPC,    18, 3'b001, 0);
        imem[30] = enc_csr(CSR_MINSTRET, 0, 3'b010, 19);
        imem[31] = 32'h3020_0073;

        #22 rst_n = 1'b1;
        wait (dbg_retire_valid && dbg_retire_pc == 32'h0000_005C);
        @(posedge clk);

        $display("\n================ Verification Results ================");
        check_reg(3,  32'd25,        "EX/MEM Forwarding (ADD)");
        check_reg(4,  32'd15,        "EX/WB Forwarding (SUB)");
        check_reg(6,  32'hFFFF_FFFB, "Signed Byte Load (LB)");
        check_reg(7,  32'd5,         "Load-Use Stall + Forward");
        check_reg(8,  32'd251,       "Unsigned Byte Load (LBU)");
        check_reg(10, 32'h0000_0123, "Halfword Store/Load (SH/LH)");
        check_reg(11, 32'd15,        "Loop & Branch Flush (Sum 1..5)");
        check_reg(15, 32'd42,        "Subroutine Call/Return (JAL/JALR)");
        check_reg(17, CAUSE_ECALL_M, "Trap Cause (ECALL -> mcause=11)");
        check_reg(18, 32'h0000_005C, "Trap Return Addr (mepc+4)");

        if (shadow_regs[19] == 32'd0) begin
            $display("[FAIL] CSR minstret did not increment");
            errors++;
        end else begin
            $display("[PASS] CSR minstret = %0d retired instructions", shadow_regs[19]);
        end

        $display("------------------------------------------------------");
        $display("Cycles: %0d | Retired: %0d | Effective IPC: %0.2f",
                 cycles, retired, real'(retired) / real'(cycles));

        if (errors == 0)
            $display("ALL TESTS PASSED.");
        else
            $display("FAILED WITH %0d ERRORS.", errors);

        $finish;
    end
endmodule
