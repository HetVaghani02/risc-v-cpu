module riscv_lsu (
    input  logic [1:0]  addr_off,
    input  logic [2:0]  funct3,
    input  logic [31:0] store_data,
    input  logic [31:0] mem_rdata,
    output logic [31:0] mem_wdata,
    output logic [3:0]  mem_wstrb,
    output logic [31:0] load_data
);
    logic [7:0]  sel_byte;
    logic [15:0] sel_half;

    // Store data replication & byte-enable strobe generation
    always_comb begin
        case (funct3)
            3'b000: begin // SB
                mem_wdata = {4{store_data[7:0]}};
                mem_wstrb = 4'b0001 << addr_off;
            end
            3'b001: begin // SH
                mem_wdata = {2{store_data[15:0]}};
                mem_wstrb = addr_off[1] ? 4'b1100 : 4'b0011;
            end
            3'b010: begin // SW
                mem_wdata = store_data;
                mem_wstrb = 4'b1111;
            end
            default: begin
                mem_wdata = 32'd0;
                mem_wstrb = 4'b0000;
            end
        endcase
    end

    // Load byte/halfword extraction & sign/zero extension
    always_comb begin
        case (addr_off)
            2'b00: sel_byte = mem_rdata[7:0];
            2'b01: sel_byte = mem_rdata[15:8];
            2'b10: sel_byte = mem_rdata[23:16];
            2'b11: sel_byte = mem_rdata[31:24];
        endcase

        sel_half = addr_off[1] ? mem_rdata[31:16] : mem_rdata[15:0];

        case (funct3)
            3'b000:  load_data = {{24{sel_byte[7]}}, sel_byte};   // LB
            3'b001:  load_data = {{16{sel_half[15]}}, sel_half};  // LH
            3'b010:  load_data = mem_rdata;                       // LW
            3'b100:  load_data = {24'd0, sel_byte};               // LBU
            3'b101:  load_data = {16'd0, sel_half};               // LHU
            default: load_data = mem_rdata;
        endcase
    end
endmodule
