module riscv_core
    import riscv_pkg::*;
#(
    parameter logic [31:0] RESET_PC = 32'h0000_0000
)(
    input  logic        clk,
    input  logic        rst_n,

    // Instruction Memory Interface (Valid/Ready)
    output logic        imem_req_valid,
    output logic [31:0] imem_addr,
    input  logic [31:0] imem_rdata,
    input  logic        imem_ready,

    // Data Memory Interface (Valid/Ready with Byte Strobes)
    output logic        dmem_req_valid,
    output logic        dmem_we,
    output logic [31:0] dmem_addr,
    output logic [31:0] dmem_wdata,
    output logic [3:0]  dmem_wstrb,
    input  logic [31:0] dmem_rdata,
    input  logic        dmem_ready,

    // Retire Trace / Debug Ports
    output logic        dbg_retire_valid,
    output logic [31:0] dbg_retire_pc,
    output logic [4:0]  dbg_retire_rd,
    output logic [31:0] dbg_retire_wdata
);
    logic [31:0] pc;
    if_id_t      if_id;
    id_ex_t      id_ex;
    ex_mem_t     ex_mem;
    mem_wb_t     mem_wb;

    logic imem_stall;
    logic dmem_stall;
    logic load_use_stall;
    logic ex_redirect;
    logic [31:0] ex_redirect_pc;

    // Stage 1: Instruction Fetch (IF)
    assign imem_req_valid = 1'b1;
    assign imem_addr      = pc;
    assign imem_stall     = imem_req_valid && !imem_ready;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc    <= RESET_PC;
            if_id <= '0;
        end else if (!dmem_stall) begin
            if (ex_redirect) begin
                pc          <= ex_redirect_pc;
                if_id.valid <= 1'b0;
            end else if (load_use_stall) begin
                // Hold PC and IF/ID
            end else if (imem_stall) begin
                if_id.valid <= 1'b0;
            end else begin
                pc          <= pc + 32'd4;
                if_id.valid <= 1'b1;
                if_id.pc    <= pc;
                if_id.instr <= imem_rdata;
            end
        end
    end

    // Stage 2: Instruction Decode & Register Read (ID)
    logic [4:0]  id_rs1, id_rs2, id_rd;
    logic [2:0]  id_funct3;
    logic [31:0] id_imm, id_rs1_data, id_rs2_data;
    logic [11:0] id_csr_addr;
    alu_op_e     id_alu_op;
    logic        id_reg_write, id_alu_src_a, id_alu_src_b;
    logic        id_mem_read, id_mem_write;
    logic        id_is_branch, id_is_jal, id_is_jalr, id_is_lui;
    logic        id_csr_en, id_csr_use_imm;
    logic        id_is_ecall, id_is_ebreak, id_is_mret;
    logic        id_uses_rs1, id_uses_rs2, id_illegal_instr;

    riscv_decoder u_decoder (
        .instr         (if_id.instr),
        .rs1           (id_rs1),
        .rs2           (id_rs2),
        .rd            (id_rd),
        .funct3        (id_funct3),
        .imm           (id_imm),
        .csr_addr      (id_csr_addr),
        .alu_op        (id_alu_op),
        .reg_write     (id_reg_write),
        .alu_src_a     (id_alu_src_a),
        .alu_src_b     (id_alu_src_b),
        .mem_read      (id_mem_read),
        .mem_write     (id_mem_write),
        .is_branch     (id_is_branch),
        .is_jal        (id_is_jal),
        .is_jalr       (id_is_jalr),
        .is_lui        (id_is_lui),
        .csr_en        (id_csr_en),
        .csr_use_imm   (id_csr_use_imm),
        .is_ecall      (id_is_ecall),
        .is_ebreak     (id_is_ebreak),
        .is_mret       (id_is_mret),
        .uses_rs1      (id_uses_rs1),
        .uses_rs2      (id_uses_rs2),
        .illegal_instr (id_illegal_instr)
    );

    riscv_regfile u_regfile (
        .clk       (clk),
        .rst_n     (rst_n),
        .we        (mem_wb.valid && mem_wb.reg_write && !dmem_stall),
        .rs1_addr  (id_rs1),
        .rs2_addr  (id_rs2),
        .rd_addr   (mem_wb.rd),
        .rd_wdata  (mem_wb.wb_data),
        .rs1_rdata (id_rs1_data),
        .rs2_rdata (id_rs2_data)
    );

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            id_ex <= '0;
        end else if (!dmem_stall) begin
            if (ex_redirect || load_use_stall) begin
                id_ex <= '0;
            end else begin
                id_ex.valid         <= if_id.valid;
                id_ex.pc            <= if_id.pc;
                id_ex.rs1_data      <= id_rs1_data;
                id_ex.rs2_data      <= id_rs2_data;
                id_ex.imm           <= id_imm;
                id_ex.rs1           <= id_rs1;
                id_ex.rs2           <= id_rs2;
                id_ex.rd            <= id_rd;
                id_ex.funct3        <= id_funct3;
                id_ex.csr_addr      <= id_csr_addr;
                id_ex.alu_op        <= id_alu_op;
                id_ex.reg_write     <= id_reg_write;
                id_ex.alu_src_a     <= id_alu_src_a;
                id_ex.alu_src_b     <= id_alu_src_b;
                id_ex.mem_read      <= id_mem_read;
                id_ex.mem_write     <= id_mem_write;
                id_ex.is_branch     <= id_is_branch;
                id_ex.is_jal        <= id_is_jal;
                id_ex.is_jalr       <= id_is_jalr;
                id_ex.is_lui        <= id_is_lui;
                id_ex.csr_en        <= id_csr_en;
                id_ex.csr_use_imm   <= id_csr_use_imm;
                id_ex.is_ecall      <= id_is_ecall;
                id_ex.is_ebreak     <= id_is_ebreak;
                id_ex.is_mret       <= id_is_mret;
                id_ex.illegal_instr <= id_illegal_instr;
            end
        end
    end

    // Stage 3: Execute, Branch Resolution, & CSR/Trap Unit (EX)
    fwd_sel_e    fwd_a, fwd_b;
    logic [31:0] ex_rs1_fwd, ex_rs2_fwd;
    logic [31:0] ex_alu_a, ex_alu_b, ex_alu_out;
    logic        ex_branch_taken;
    logic [31:0] ex_csr_rdata, ex_csr_wdata, csr_mtvec, csr_mepc;
    logic        ex_trap_taken;
    logic [31:0] ex_trap_cause;
    logic [31:0] ex_result;

    riscv_hazard u_hazard (
        .id_valid       (if_id.valid),
        .id_rs1         (id_rs1),
        .id_rs2         (id_rs2),
        .id_uses_rs1    (id_uses_rs1),
        .id_uses_rs2    (id_uses_rs2),
        .ex_valid       (id_ex.valid),
        .ex_mem_read    (id_ex.mem_read),
        .ex_rd          (id_ex.rd),
        .ex_rs1         (id_ex.rs1),
        .ex_rs2         (id_ex.rs2),
        .mem_valid      (ex_mem.valid),
        .mem_reg_write  (ex_mem.reg_write),
        .mem_rd         (ex_mem.rd),
        .wb_valid       (mem_wb.valid),
        .wb_reg_write   (mem_wb.reg_write),
        .wb_rd          (mem_wb.rd),
        .load_use_stall (load_use_stall),
        .fwd_a          (fwd_a),
        .fwd_b          (fwd_b)
    );

    always_comb begin
        unique case (fwd_a)
            FWD_MEM: ex_rs1_fwd = ex_mem.result;
            FWD_WB:  ex_rs1_fwd = mem_wb.wb_data;
            default: ex_rs1_fwd = id_ex.rs1_data;
        endcase

        unique case (fwd_b)
            FWD_MEM: ex_rs2_fwd = ex_mem.result;
            FWD_WB:  ex_rs2_fwd = mem_wb.wb_data;
            default: ex_rs2_fwd = id_ex.rs2_data;
        endcase
    end

    assign ex_alu_a = id_ex.alu_src_a ? id_ex.pc  : ex_rs1_fwd;
    assign ex_alu_b = id_ex.alu_src_b ? id_ex.imm : ex_rs2_fwd;

    riscv_alu u_alu (
        .a            (ex_alu_a),
        .b            (ex_alu_b),
        .alu_op       (id_ex.alu_op),
        .br_a         (ex_rs1_fwd),
        .br_b         (ex_rs2_fwd),
        .funct3       (id_ex.funct3),
        .result       (ex_alu_out),
        .branch_taken (ex_branch_taken)
    );

    always_comb begin
        ex_trap_taken = 1'b0;
        ex_trap_cause = 32'd0;
        if (id_ex.valid) begin
            if (id_ex.illegal_instr) begin
                ex_trap_taken = 1'b1;
                ex_trap_cause = CAUSE_ILLEGAL_INSTR;
            end else if (id_ex.is_ecall) begin
                ex_trap_taken = 1'b1;
                ex_trap_cause = CAUSE_ECALL_M;
            end else if (id_ex.is_ebreak) begin
                ex_trap_taken = 1'b1;
                ex_trap_cause = CAUSE_BREAKPOINT;
            end
        end
    end

    assign ex_csr_wdata = id_ex.csr_use_imm ? {27'd0, id_ex.rs1} : ex_rs1_fwd;

    riscv_csr u_csr (
        .clk         (clk),
        .rst_n       (rst_n),
        .csr_en      (id_ex.valid && id_ex.csr_en && !dmem_stall),
        .csr_addr    (id_ex.csr_addr),
        .funct3      (id_ex.funct3),
        .rs1_field   (id_ex.rs1),
        .csr_wdata   (ex_csr_wdata),
        .trap_taken  (ex_trap_taken && !dmem_stall),
        .trap_pc     (id_ex.pc),
        .trap_cause  (ex_trap_cause),
        .instret_inc (mem_wb.valid && !dmem_stall),
        .csr_rdata   (ex_csr_rdata),
        .mtvec_o     (csr_mtvec),
        .mepc_o      (csr_mepc)
    );

    always_comb begin
        ex_redirect    = 1'b0;
        ex_redirect_pc = 32'd0;
        if (id_ex.valid) begin
            if (ex_trap_taken) begin
                ex_redirect    = 1'b1;
                ex_redirect_pc = csr_mtvec;
            end else if (id_ex.is_mret) begin
                ex_redirect    = 1'b1;
                ex_redirect_pc = csr_mepc;
            end else if (id_ex.is_jalr) begin
                ex_redirect    = 1'b1;
                ex_redirect_pc = {ex_alu_out[31:1], 1'b0};
            end else if (id_ex.is_jal || (id_ex.is_branch && ex_branch_taken)) begin
                ex_redirect    = 1'b1;
                ex_redirect_pc = id_ex.pc + id_ex.imm;
            end
        end
    end

    always_comb begin
        if (id_ex.is_jal || id_ex.is_jalr)
            ex_result = id_ex.pc + 32'd4;
        else if (id_ex.is_lui)
            ex_result = id_ex.imm;
        else if (id_ex.csr_en)
            ex_result = ex_csr_rdata;
        else
            ex_result = ex_alu_out;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_mem <= '0;
        end else if (!dmem_stall) begin
            ex_mem.valid      <= id_ex.valid && !ex_trap_taken;
            ex_mem.pc         <= id_ex.pc;
            ex_mem.result     <= ex_result;
            ex_mem.store_data <= ex_rs2_fwd;
            ex_mem.rd         <= id_ex.rd;
            ex_mem.funct3     <= id_ex.funct3;
            ex_mem.reg_write  <= id_ex.reg_write && !ex_trap_taken;
            ex_mem.mem_read   <= id_ex.mem_read  && !ex_trap_taken;
            ex_mem.mem_write  <= id_ex.mem_write && !ex_trap_taken;
        end
    end

    // Stage 4: Memory Access (MEM)
    logic [31:0] lsu_load_data;

    riscv_lsu u_lsu (
        .addr_off   (ex_mem.result[1:0]),
        .funct3     (ex_mem.funct3),
        .store_data (ex_mem.store_data),
        .mem_rdata  (dmem_rdata),
        .mem_wdata  (dmem_wdata),
        .mem_wstrb  (dmem_wstrb),
        .load_data  (lsu_load_data)
    );

    assign dmem_req_valid = ex_mem.valid && (ex_mem.mem_read || ex_mem.mem_write);
    assign dmem_we        = ex_mem.mem_write;
    assign dmem_addr      = {ex_mem.result[31:2], 2'b00};
    assign dmem_stall     = dmem_req_valid && !dmem_ready;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_wb <= '0;
        end else if (!dmem_stall) begin
            mem_wb.valid     <= ex_mem.valid;
            mem_wb.pc        <= ex_mem.pc;
            mem_wb.wb_data   <= ex_mem.mem_read ? lsu_load_data : ex_mem.result;
            mem_wb.rd        <= ex_mem.rd;
            mem_wb.reg_write <= ex_mem.reg_write;
        end
    end

    // Stage 5: Writeback & Retire Trace (WB)
    assign dbg_retire_valid = mem_wb.valid && !dmem_stall;
    assign dbg_retire_pc    = mem_wb.pc;
    assign dbg_retire_rd    = mem_wb.reg_write ? mem_wb.rd : 5'd0;
    assign dbg_retire_wdata = mem_wb.wb_data;

endmodule
