#!/bin/bash
REPO=../..
mkdir -p build logs
echo "problem,design,errors" > results.csv
for tb in tb/tb_*.v; do
  p=$(basename "$tb" .v); p=${p#tb_}
  for d in "$REPO"/llm_designs/{chatgpt,gemini,claude}/*_"$p".v "$REPO"/student_designs/my_"$p".v; do
    [ -f "$d" ] || continue
    name=$(basename "$d" .v)
    if ! iverilog -g2005 -o build/"$name" "$tb" "$d" 2> logs/"$name".log; then
      echo "$p,$name,COMPILE_ERROR" | tee -a results.csv; continue
    fi
    vvp -n build/"$name" > logs/"$name".log
    e=$(grep -o "errors = [0-9]*" logs/"$name".log | tail -1 | awk '{print $3}')
    echo "$p,$name,${e:-NO_RESULT}" | tee -a results.csv
  done
done
