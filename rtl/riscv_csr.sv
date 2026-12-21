module riscv_csr
    import riscv_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,
    input  logic        csr_en,
    input  logic [11:0] csr_addr,
    input  logic [2:0]  funct3,
    input  logic [4:0]  rs1_field,
    input  logic [31:0] csr_wdata,
    input  logic        trap_taken,
    input  logic [31:0] trap_pc,
    input  logic [31:0] trap_cause,
    input  logic        instret_inc,
    output logic [31:0] csr_rdata,
    output logic [31:0] mtvec_o,
    output logic [31:0] mepc_o
);
    logic [31:0] mtvec, mscratch, mepc, mcause;
    logic [63:0] mcycle, minstret;
    logic [31:0] next_val;
    logic        do_write;

    assign mtvec_o = mtvec;
    assign mepc_o  = mepc;

    always_comb begin
        case (csr_addr)
            CSR_MTVEC:                  csr_rdata = mtvec;
            CSR_MSCRATCH:               csr_rdata = mscratch;
            CSR_MEPC:                   csr_rdata = mepc;
            CSR_MCAUSE:                 csr_rdata = mcause;
            CSR_MCYCLE,   CSR_CYCLE:    csr_rdata = mcycle[31:0];
            CSR_MCYCLEH,  CSR_CYCLEH:   csr_rdata = mcycle[63:32];
            CSR_MINSTRET, CSR_INSTRET:  csr_rdata = minstret[31:0];
            CSR_MINSTRETH,CSR_INSTRETH: csr_rdata = minstret[63:32];
            CSR_MHARTID:                csr_rdata = 32'd0;
            default:                    csr_rdata = 32'd0;
        endcase
    end

    always_comb begin
        do_write = 1'b0;
        next_val = csr_rdata;
        if (csr_en) begin
            case (funct3[1:0])
                2'b01: begin // CSRRW / CSRRWI
                    do_write = 1'b1;
                    next_val = csr_wdata;
                end
                2'b10: begin // CSRRS / CSRRSI
                    do_write = (rs1_field != 5'd0);
                    next_val = csr_rdata | csr_wdata;
                end
                2'b11: begin // CSRRC / CSRRCI
                    do_write = (rs1_field != 5'd0);
                    next_val = csr_rdata & ~csr_wdata;
                end
                default: ;
            endcase
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mtvec    <= 32'd0;
            mscratch <= 32'd0;
            mepc     <= 32'd0;
            mcause   <= 32'd0;
            mcycle   <= 64'd0;
            minstret <= 64'd0;
        end else begin
            mcycle <= mcycle + 64'd1;
            if (instret_inc)
                minstret <= minstret + 64'd1;

            if (trap_taken) begin
                mepc   <= {trap_pc[31:2], 2'b00};
                mcause <= trap_cause;
            end else if (do_write) begin
                case (csr_addr)
                    CSR_MTVEC:    mtvec    <= {next_val[31:2], 2'b00};
                    CSR_MSCRATCH: mscratch <= next_val;
                    CSR_MEPC:     mepc     <= {next_val[31:2], 2'b00};
                    CSR_MCAUSE:   mcause   <= next_val;
                    default: ;
                endcase
            end
        end
    end
endmodule
