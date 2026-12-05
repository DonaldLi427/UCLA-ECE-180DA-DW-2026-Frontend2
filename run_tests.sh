#!/bin/bash
for t in decoder_tb fetch_tb btb_tb tage_tb free_list_tb rename_tb rob_tb; do
    ./obj_$t/V$t | grep -v "^- "
done

echo "tb_frontend: full frontend with stub backend, 20 random seeds"
pass=0
for s in $(seq 1 20); do
    out=$(./obj_tb_frontend/Vtb_frontend +seed=$s)
    if echo "$out" | grep -q "tb_frontend PASS"; then
        pass=$((pass + 1))
    else
        echo "$out" | grep -v "^- "
    fi
done
./obj_tb_frontend/Vtb_frontend +seed=1 | grep "^seed"
echo "tb_frontend: $pass of 20 seeds passed"
