#!/bin/bash
PKGS="common/rv32_ooo_pkg.sv common/instruction_memory_pkg.sv rtl/fe_pkg.sv"
IFS_FILES="common/instruction_memory_if.sv common/frontend_backend_if.sv common/elastic_buffer.sv"
RTL="rtl/decoder.sv rtl/fetch.sv rtl/btb.sv rtl/tage.sv rtl/free_list.sv rtl/rename.sv rtl/rob.sv rtl/frontend_top.sv"
FLAGS="--binary --timing -Wno-fatal -Wno-lint -Wno-style +define+ENABLE_PROTOCOL_ASSERTIONS"

build() {
    top=$1
    shift
    verilator $FLAGS --top-module $top -Mdir obj_$top "$@" > obj_$top.log 2>&1 && echo "built $top" || echo "BUILD FAILED $top (see obj_$top.log)"
}

build decoder_tb   common/rv32_ooo_pkg.sv rtl/decoder.sv tb/decoder_tb.sv
build fetch_tb     common/rv32_ooo_pkg.sv rtl/fe_pkg.sv rtl/fetch.sv tb/fetch_tb.sv
build btb_tb       common/rv32_ooo_pkg.sv rtl/btb.sv tb/btb_tb.sv
build tage_tb      common/rv32_ooo_pkg.sv rtl/tage.sv tb/tage_tb.sv
build free_list_tb common/rv32_ooo_pkg.sv rtl/free_list.sv tb/free_list_tb.sv
build rename_tb    common/rv32_ooo_pkg.sv rtl/fe_pkg.sv rtl/free_list.sv rtl/rename.sv tb/rename_tb.sv
build rob_tb       common/rv32_ooo_pkg.sv rtl/rob.sv tb/rob_tb.sv
build tb_frontend  $PKGS $IFS_FILES $RTL tb/tb_frontend.sv
