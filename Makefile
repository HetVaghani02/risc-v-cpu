RTL_SRCS := rtl/riscv_pkg.sv \
            rtl/riscv_regfile.sv \
            rtl/riscv_decoder.sv \
            rtl/riscv_alu.sv \
            rtl/riscv_lsu.sv \
            rtl/riscv_csr.sv \
            rtl/riscv_hazard.sv \
            rtl/riscv_core.sv

TB_SRCS  := tb/tb_riscv_core.sv
TOP      := tb_riscv_core
BUILD    := obj_dir
SIM_BIN  := $(BUILD)/V$(TOP)

.PHONY: all lint build sim wave clean

all: sim

lint:
	verilator --lint-only -Wall -Wno-DECLFILENAME -Wno-UNUSED --top-module riscv_core $(RTL_SRCS)

build:
	verilator --binary -j 0 --trace -Wall -Wno-DECLFILENAME -Wno-UNUSED --top-module $(TOP) $(RTL_SRCS) $(TB_SRCS)

sim: build
	./$(SIM_BIN)

wave:
	gtkwave riscv_core.vcd &

clean:
	rm -rf $(BUILD) riscv_core.vcd
