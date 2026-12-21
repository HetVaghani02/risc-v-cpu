module riscv_decoder
    import riscv_pkg::*;
(
    input  logic [31:0] instr,
    output logic [4:0]  rs1,
    output logic [4:0]  rs2,
    output logic [4:0]  rd,
    output logic [2:0]  funct3,
    output logic [31:0] imm,
    output logic [11:0] csr_addr,
    output alu_op_e     alu_op,
    output logic        reg_write,
    output logic        alu_src_a,
    output logic        alu_src_b,
    output logic        mem_read,
    output logic        mem_write,
    output logic        is_branch,
    output logic        is_jal,
    output logic        is_jalr,
    output logic        is_lui,
    output logic        csr_en,
    output logic        csr_use_imm,
    output logic        is_ecall,
    output logic        is_ebreak,
    output logic        is_mret,
    output logic        uses_rs1,
    output logic        uses_rs2,
    output logic        illegal_instr
);
    logic [6:0] opcode;
    logic [6:0] funct7;

    assign opcode   = instr[6:0];
    assign rd       = instr[11:7];
    assign funct3   = instr[14:12];
    assign rs1      = instr[19:15];
    assign rs2      = instr[24:20];
    assign funct7   = instr[31:25];
    assign csr_addr = instr[31:20];

    // Immediate Generator (I, S, B, U, J formats)
    always_comb begin
        unique case (opcode)
            OP_IMM, OP_LOAD, OP_JALR:
                imm = {{20{instr[31]}}, instr[31:20]};
            OP_STORE:
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            OP_BRANCH:
                imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            OP_LUI, OP_AUIPC:
                imm = {instr[31:12], 12'b0};
            OP_JAL:
                imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            default:
                imm = 32'd0;
        endcase
    end

    // Main Control & Illegal Instruction Decoder
    always_comb begin
        // Safe defaults (prevents latch inference)
        alu_op        = ALU_ADD;
        reg_write     = 1'b0;
        alu_src_a     = 1'b0;
        alu_src_b     = 1'b0;
        mem_read      = 1'b0;
        mem_write     = 1'b0;
        is_branch     = 1'b0;
        is_jal        = 1'b0;
        is_jalr       = 1'b0;
        is_lui        = 1'b0;
        csr_en        = 1'b0;
        csr_use_imm   = 1'b0;
        is_ecall      = 1'b0;
        is_ebreak     = 1'b0;
        is_mret       = 1'b0;
        uses_rs1      = 1'b0;
        uses_rs2      = 1'b0;
        illegal_instr = 1'b0;

        case (opcode)
            OP_LUI: begin
                reg_write = 1'b1;
                is_lui    = 1'b1;
            end

            OP_AUIPC: begin
                reg_write = 1'b1;
                alu_src_a = 1'b1;
                alu_src_b = 1'b1;
                alu_op    = ALU_ADD;
            end

            OP_JAL: begin
                reg_write = 1'b1;
                is_jal    = 1'b1;
            end

            OP_JALR: begin
                if (funct3 == 3'b000) begin
                    reg_write = 1'b1;
                    alu_src_b = 1'b1;
                    is_jalr   = 1'b1;
                    uses_rs1  = 1'b1;
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            OP_BRANCH: begin
                if (funct3 != 3'b010 && funct3 != 3'b011) begin
                    is_branch = 1'b1;
                    uses_rs1  = 1'b1;
                    uses_rs2  = 1'b1;
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            OP_LOAD: begin
                if (funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010 ||
                    funct3 == 3'b100 || funct3 == 3'b101) begin
                    reg_write = 1'b1;
                    alu_src_b = 1'b1;
                    mem_read  = 1'b1;
                    uses_rs1  = 1'b1;
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            OP_STORE: begin
                if (funct3 == 3'b000 || funct3 == 3'b001 || funct3 == 3'b010) begin
                    alu_src_b = 1'b1;
                    mem_write = 1'b1;
                    uses_rs1  = 1'b1;
                    uses_rs2  = 1'b1;
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            OP_IMM: begin
                reg_write = 1'b1;
                alu_src_b = 1'b1;
                uses_rs1  = 1'b1;
                case (funct3)
                    3'b000: alu_op = ALU_ADD;
                    3'b010: alu_op = ALU_SLT;
                    3'b011: alu_op = ALU_SLTU;
                    3'b100: alu_op = ALU_XOR;
                    3'b110: alu_op = ALU_OR;
                    3'b111: alu_op = ALU_AND;
                    3'b001: begin
                        alu_op = ALU_SLL;
                        if (funct7 != 7'b0000000) illegal_instr = 1'b1;
                    end
                    3'b101: begin
                        if (funct7 == 7'b0000000)      alu_op = ALU_SRL;
                        else if (funct7 == 7'b0100000) alu_op = ALU_SRA;
                        else                           illegal_instr = 1'b1;
                    end
                endcase
            end

            OP_REG: begin
                reg_write = 1'b1;
                uses_rs1  = 1'b1;
                uses_rs2  = 1'b1;
                if (funct7 == 7'b0000000) begin
                    case (funct3)
                        3'b000: alu_op = ALU_ADD;
                        3'b001: alu_op = ALU_SLL;
                        3'b010: alu_op = ALU_SLT;
                        3'b011: alu_op = ALU_SLTU;
                        3'b100: alu_op = ALU_XOR;
                        3'b101: alu_op = ALU_SRL;
                        3'b110: alu_op = ALU_OR;
                        3'b111: alu_op = ALU_AND;
                    endcase
                end else if (funct7 == 7'b0100000) begin
                    case (funct3)
                        3'b000: alu_op = ALU_SUB;
                        3'b101: alu_op = ALU_SRA;
                        default: illegal_instr = 1'b1;
                    endcase
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            OP_FENCE: begin
                // In-order core: architectural NOP
            end

            OP_SYSTEM: begin
                if (funct3 == 3'b000) begin
                    if (instr == 32'h0000_0073)      is_ecall      = 1'b1;
                    else if (instr == 32'h0010_0073) is_ebreak     = 1'b1;
                    else if (instr == 32'h3020_0073) is_mret       = 1'b1;
                    else                             illegal_instr = 1'b1;
                end else if (funct3 != 3'b100) begin
                    reg_write   = 1'b1;
                    csr_en      = 1'b1;
                    csr_use_imm = funct3[2];
                    uses_rs1    = ~funct3[2];
                end else begin
                    illegal_instr = 1'b1;
                end
            end

            default: illegal_instr = 1'b1;
        endcase
    end
endmodule
