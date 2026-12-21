package riscv_pkg;

    // RV32I Base Opcodes
    typedef enum logic [6:0] {
        OP_LUI    = 7'b0110111,
        OP_AUIPC  = 7'b0010111,
        OP_JAL    = 7'b1101111,
        OP_JALR   = 7'b1100111,
        OP_BRANCH = 7'b1100011,
        OP_LOAD   = 7'b0000011,
        OP_STORE  = 7'b0100011,
        OP_IMM    = 7'b0010011,
        OP_REG    = 7'b0110011,
        OP_FENCE  = 7'b0001111,
        OP_SYSTEM = 7'b1110011
    } opcode_e;

    // ALU Operation Encodings
    typedef enum logic [3:0] {
        ALU_ADD  = 4'd0,
        ALU_SUB  = 4'd1,
        ALU_SLL  = 4'd2,
        ALU_SLT  = 4'd3,
        ALU_SLTU = 4'd4,
        ALU_XOR  = 4'd5,
        ALU_SRL  = 4'd6,
        ALU_SRA  = 4'd7,
        ALU_OR   = 4'd8,
        ALU_AND  = 4'd9
    } alu_op_e;

    // Forwarding Source Select
    typedef enum logic [1:0] {
        FWD_NONE = 2'b00,
        FWD_MEM  = 2'b01,
        FWD_WB   = 2'b10
    } fwd_sel_e;

    // Machine-Mode CSR Addresses
    localparam logic [11:0] CSR_MTVEC     = 12'h305;
    localparam logic [11:0] CSR_MSCRATCH  = 12'h340;
    localparam logic [11:0] CSR_MEPC      = 12'h341;
    localparam logic [11:0] CSR_MCAUSE    = 12'h342;
    localparam logic [11:0] CSR_MCYCLE    = 12'hB00;
    localparam logic [11:0] CSR_MINSTRET  = 12'hB02;
    localparam logic [11:0] CSR_MCYCLEH   = 12'hB80;
    localparam logic [11:0] CSR_MINSTRETH = 12'hB82;
    localparam logic [11:0] CSR_CYCLE     = 12'hC00;
    localparam logic [11:0] CSR_INSTRET   = 12'hC02;
    localparam logic [11:0] CSR_CYCLEH    = 12'hC80;
    localparam logic [11:0] CSR_INSTRETH  = 12'hC82;
    localparam logic [11:0] CSR_MHARTID   = 12'hF14;

    // Exception Cause Codes
    localparam logic [31:0] CAUSE_ILLEGAL_INSTR = 32'd2;
    localparam logic [31:0] CAUSE_BREAKPOINT    = 32'd3;
    localparam logic [31:0] CAUSE_ECALL_M       = 32'd11;

    // Pipeline Register: IF -> ID
    typedef struct packed {
        logic        valid;
        logic [31:0] pc;
        logic [31:0] instr;
    } if_id_t;

    // Pipeline Register: ID -> EX
    typedef struct packed {
        logic        valid;
        logic [31:0] pc;
        logic [31:0] rs1_data;
        logic [31:0] rs2_data;
        logic [31:0] imm;
        logic [4:0]  rs1;
        logic [4:0]  rs2;
        logic [4:0]  rd;
        logic [2:0]  funct3;
        logic [11:0] csr_addr;
        alu_op_e     alu_op;
        logic        reg_write;
        logic        alu_src_a;   // 0: rs1, 1: pc (AUIPC)
        logic        alu_src_b;   // 0: rs2, 1: imm
        logic        mem_read;
        logic        mem_write;
        logic        is_branch;
        logic        is_jal;
        logic        is_jalr;
        logic        is_lui;
        logic        csr_en;
        logic        csr_use_imm;
        logic        is_ecall;
        logic        is_ebreak;
        logic        is_mret;
        logic        illegal_instr;
    } id_ex_t;

    // Pipeline Register: EX -> MEM
    typedef struct packed {
        logic        valid;
        logic [31:0] pc;
        logic [31:0] result;      // ALU / LUI / PC+4 / CSR result (also MEM addr)
        logic [31:0] store_data;  // Forwarded rs2 data for stores
        logic [4:0]  rd;
        logic [2:0]  funct3;
        logic        reg_write;
        logic        mem_read;
        logic        mem_write;
    } ex_mem_t;

    // Pipeline Register: MEM -> WB
    typedef struct packed {
        logic        valid;
        logic [31:0] pc;
        logic [31:0] wb_data;
        logic [4:0]  rd;
        logic        reg_write;
    } mem_wb_t;

endpackage
