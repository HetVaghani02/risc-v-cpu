module riscv_alu
    import riscv_pkg::*;
(
    input  logic [31:0] a,
    input  logic [31:0] b,
    input  alu_op_e     alu_op,
    input  logic [31:0] br_a,
    input  logic [31:0] br_b,
    input  logic [2:0]  funct3,
    output logic [31:0] result,
    output logic        branch_taken
);
    always_comb begin
        unique case (alu_op)
            ALU_ADD:  result = a + b;
            ALU_SUB:  result = a - b;
            ALU_SLL:  result = a << b[4:0];
            ALU_SLT:  result = {31'd0, ($signed(a) < $signed(b))};
            ALU_SLTU: result = {31'd0, (a < b)};
            ALU_XOR:  result = a ^ b;
            ALU_SRL:  result = a >> b[4:0];
            ALU_SRA:  result = $unsigned($signed(a) >>> b[4:0]);
            ALU_OR:   result = a | b;
            ALU_AND:  result = a & b;
            default:  result = 32'd0;
        endcase
    end

    always_comb begin
        case (funct3)
            3'b000:  branch_taken = (br_a == br_b);                   // BEQ
            3'b001:  branch_taken = (br_a != br_b);                   // BNE
            3'b100:  branch_taken = ($signed(br_a) <  $signed(br_b)); // BLT
            3'b101:  branch_taken = ($signed(br_a) >= $signed(br_b)); // BGE
            3'b110:  branch_taken = (br_a <  br_b);                   // BLTU
            3'b111:  branch_taken = (br_a >= br_b);                   // BGEU
            default: branch_taken = 1'b0;
        endcase
    end
endmodule
