module riscv_hazard
    import riscv_pkg::*;
(
    input  logic       id_valid,
    input  logic [4:0] id_rs1,
    input  logic [4:0] id_rs2,
    input  logic       id_uses_rs1,
    input  logic       id_uses_rs2,
    input  logic       ex_valid,
    input  logic       ex_mem_read,
    input  logic [4:0] ex_rd,
    input  logic [4:0] ex_rs1,
    input  logic [4:0] ex_rs2,
    input  logic       mem_valid,
    input  logic       mem_reg_write,
    input  logic [4:0] mem_rd,
    input  logic       wb_valid,
    input  logic       wb_reg_write,
    input  logic [4:0] wb_rd,
    output logic       load_use_stall,
    output fwd_sel_e   fwd_a,
    output fwd_sel_e   fwd_b
);
    always_comb begin
        load_use_stall = 1'b0;
        if (id_valid && ex_valid && ex_mem_read && (ex_rd != 5'd0)) begin
            if ((id_uses_rs1 && (ex_rd == id_rs1)) ||
                (id_uses_rs2 && (ex_rd == id_rs2))) begin
                load_use_stall = 1'b1;
            end
        end
    end

    always_comb begin
        if (mem_valid && mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs1))
            fwd_a = FWD_MEM;
        else if (wb_valid && wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs1))
            fwd_a = FWD_WB;
        else
            fwd_a = FWD_NONE;

        if (mem_valid && mem_reg_write && (mem_rd != 5'd0) && (mem_rd == ex_rs2))
            fwd_b = FWD_MEM;
        else if (wb_valid && wb_reg_write && (wb_rd != 5'd0) && (wb_rd == ex_rs2))
            fwd_b = FWD_WB;
        else
            fwd_b = FWD_NONE;
    end
endmodule
