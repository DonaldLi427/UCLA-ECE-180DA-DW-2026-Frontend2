# RV32I 2-Wide Superscalar Out-of-Order Frontend

2-wide superscalar out-of-order RISC-V (RV32I + CSR) frontend featuring a dual-issue Fetch unit, BTB + TAGE branch prediction, parallel Combinational Decoders, Register Alias Table (RAT) + 64-entry Free List, and a 16-entry Reorder Buffer (ROB).

## 1. Quick Start (Verilator)

Run the build and regression suite from the repository root:

    chmod +x build.sh run_tests.sh
    ./build.sh
    ./run_tests.sh

This compiles and executes all 7 unit testbenches (`decoder_tb`, `fetch_tb`, `btb_tb`, `tage_tb`, `free_list_tb`, `rename_tb`, `rob_tb`) plus `tb_frontend` (20 random seeds) with `+define+ENABLE_PROTOCOL_ASSERTIONS` enabled.

## 2. Repository Layout & Compile Order

Compile files in the following dependency order:

1. **Packages:**
   - `common/rv32_ooo_pkg.sv` (64 physical registers, 16 ROB entries / 6-bit tags, `decoded_uop_t`)
   - `common/instruction_memory_pkg.sv`
   - `rtl/fe_pkg.sv`
2. **Interfaces & Common Primitives:**
   - `common/instruction_memory_if.sv`
   - `common/frontend_backend_if.sv`
   - `common/elastic_buffer.sv`
3. **Frontend RTL:**
   - `rtl/decoder.sv`, `rtl/fetch.sv`, `rtl/btb.sv`, `rtl/tage.sv`, `rtl/free_list.sv`, `rtl/rename.sv`, `rtl/rob.sv`
   - `rtl/frontend_top.sv` (top-level wrapper)

Reference wiring with a stub backend and synchronous instruction memory is in `tb/tb_frontend.sv`.

## 3. Top-Level Integration (`frontend_top`)

`frontend_top` connects to instruction memory via `instruction_memory_if` and to the backend via `frontend_backend_if` (active-low synchronous reset `rst_ni`):

    frontend_top u_frontend (
        .clk_i              (clk),
        .rst_ni             (rst_n),
        .imem               (imem_if),
        .fb                 (fb_if),
        .branch_count_o     (branch_count),
        .mispredict_count_o (mispredict_count)
    );

## 4. Backend Interface Contract (`frontend_backend_if`)

All protocol rules below are checked automatically when compiled with `+define+ENABLE_PROTOCOL_ASSERTIONS`:

- **Prefix Dispatch (`dispatch_count` / `dispatch_accept_count`):** `dispatch_count` indicates `0`, `1`, or `2` valid renamed instructions (`uop0`/`rob_tag0` in Lane 0, `uop1`/`rob_tag1` in Lane 1). The backend must assert `dispatch_accept_count <= dispatch_count` using strict prefix acceptance (accepting Lane 0 before Lane 1).
- **Single Pending Branch:** At most **1 unresolved branch** may be in flight at any time; `branch_result_tag` always identifies that single pending branch.
- **1-Cycle Branch Mispredict Recovery:** When `branch_resolve_valid && branch_mispredict` is asserted, the frontend squashes younger instructions and restores PC, RAT, Free List, and ROB state on **that same rising clock edge**. During a mispredict cycle, `dispatch_accept_count` must be `0`.
- **Out-of-Order Completion (`complete0_*`, `complete1_*`):** Up to 2 instructions may complete per cycle in any order by asserting `valid` alongside the 6-bit `rob_tag` assigned at dispatch.
- **In-Order Retirement & Halt (`retire_valid`, `halted`):** The ROB retires up to 1 instruction per cycle in program order and automatically frees `retire_old_pdest` internally. If an illegal instruction or fetch fault reaches the ROB head, the frontend asserts `halted` and stops retiring.

## 5. Instruction Memory Contract (`instruction_memory_if`)

`frontend_top` does not instantiate an internal ROM. At the full-CPU top level, connect `imem` to a synchronous instruction memory/cache with:
- **1-cycle read latency** returning 64-bit 8-byte-aligned pairs (`{inst[PC+4], inst[PC]}`).
- **Output hold on stall:** When `imem.read_enable == 0`, memory must hold `imem.data` and `imem.error` steady until `read_enable` is re-asserted.
