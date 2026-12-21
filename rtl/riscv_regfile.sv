module riscv_regfile (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        we,
    input  logic [4:0]  rs1_addr,
    input  logic [4:0]  rs2_addr,
    input  logic [4:0]  rd_addr,
    input  logic [31:0] rd_wdata,
    output logic [31:0] rs1_rdata,
    output logic [31:0] rs2_rdata
);
    logic [31:0] regs [1:31];

    // Synchronous write (x0 is hardwired to zero)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 1; i < 32; i++)
                regs[i] <= 32'd0;
        end else if (we && (rd_addr != 5'd0)) begin
            regs[rd_addr] <= rd_wdata;
        end
    end

    // Asynchronous read with same-cycle WB-to-ID internal forwarding
    always_comb begin
        if (rs1_addr == 5'd0)
            rs1_rdata = 32'd0;
        else if (we && (rd_addr == rs1_addr))
            rs1_rdata = rd_wdata;
        else
            rs1_rdata = regs[rs1_addr];

        if (rs2_addr == 5'd0)
            rs2_rdata = 32'd0;
        else if (we && (rd_addr == rs2_addr))
            rs2_rdata = rd_wdata;
        else
            rs2_rdata = regs[rs2_addr];
    end
endmodule
