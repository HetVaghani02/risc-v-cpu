# RV32I + Zicsr 5-Stage Pipelined RISC-V Core

A clean, synthesizable, 32-bit in-order **RISC-V (RV32I + Zicsr)** processor core implemented in **SystemVerilog (IEEE 1800-2017)**.

![RV32I + Zicsr 5-Stage Pipelined RISC-V Core Architecture](docs/architecture.png)

## Key Features

- **5-Stage In-Order Pipeline:** `IF` -> `ID` -> `EX` -> `MEM` -> `WB` with packed SystemVerilog pipeline registers.
- **Full RV32I Base ISA:** All integer ALU, branch, jump (`JAL`/`JALR`), upper-immediate (`LUI`/`AUIPC`), and sub-word load/store instructions (`LB`, `LH`, `LW`, `LBU`, `LHU`, `SB`, `SH`, `SW` with 4-bit write strobes).
- **Hardware Hazard Resolution:** Full `MEM->EX` and `WB->EX` data forwarding, internal `WB->ID` register-file bypass, automatic 1-cycle load-use hazard stalling, and branch/trap pipeline flushing.
- **Machine-Mode CSRs & Precise Traps (`Zicsr`):** Supports `CSRRW/S/C` (+ immediate variants), `ECALL`, `EBREAK`, `MRET`, illegal instruction detection, `mtvec`, `mepc`, `mcause`, `mscratch`, and 64-bit `mcycle`/`minstret` hardware counters.
- **Stallable Harvard Bus:** Handshaked `valid`/`ready` instruction and data memory interfaces compatible with wait-state SRAMs, caches, or AXI4-Lite/Wishbone bridges.
- **Verification Ready:** Self-checking testbench injecting 1-cycle data-memory wait states, retire-port scoreboard verification, and live IPC reporting.

## Repository Structure

```text
├── docs/
│   └── architecture.png     # Microarchitecture block diagram
├── rtl/
│   ├── riscv_pkg.sv         # ISA opcodes, CSRs, and packed pipeline structs
│   ├── riscv_regfile.sv     # 32x32 register file with WB-to-ID bypass
│   ├── riscv_decoder.sv     # RV32I + Zicsr decoder & illegal instruction check
│   ├── riscv_alu.sv         # 32-bit ALU & signed/unsigned branch comparator
│   ├── riscv_lsu.sv         # Load/Store unit (byte/halfword alignment & strobes)
│   ├── riscv_csr.sv         # Machine-mode CSRs & performance counters
│   ├── riscv_hazard.sv      # Forwarding & load-use stall controller
│   └── riscv_core.sv        # Top-level 5-stage processor core
├── tb/
│   └── tb_riscv_core.sv     # Self-checking testbench with memory backpressure
├── Makefile                 # Verilator lint, build, sim, and GTKWave targets
├── LICENSE
└── README.md
```

## Quick Start

Requires [Verilator](https://verilator.org/) (v5.0+ for `--binary`) and optionally [GTKWave](http://gtkwave.sourceforge.net/).

```bash
# Static lint check
make lint

# Compile and run self-checking verification suite
make sim

# Open waveforms in GTKWave
make wave
```

## Roadmap

- [ ] RV32M Hardware Multiply / Divide extension
- [ ] 2-bit Branch History Table (BHT) in Fetch stage
- [ ] AXI4-Lite / Wishbone bus bridge + UART peripheral for FPGA deployment
