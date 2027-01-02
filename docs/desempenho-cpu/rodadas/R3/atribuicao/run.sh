#!/bin/bash
set -euo pipefail
root="$(pwd -P)"; d="$root/asc-run-r3/atribuicao-7"; g="$root/asc-run/Godot_v4.7.2-stable_linux.x86_64"
export ASC_CLK_TCK="$(getconf CLK_TCK)" OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 OPENBLAS_CORETYPE=Haswell
for job in "$@"; do
 rev="${job%%:*}"; run="${job#*:}"; project="$root/asc-qa-cratera-r$rev"
 if test -f "$root/asc-run-r3/gut.finish";then echo "integral finished; stop before official replay";exit 8;fi
 home="$d/home-$rev-$run"; export HOME="$home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_CACHE_HOME="$home/cache";mkdir -p "$home"
 date -uIseconds > "$d/R$rev-$run.start"
 if [[ "$run" == positive ]]; then
  timeout 180 nice -n 15 taskset -c 0-2 prlimit --as=6442450944 -- "$g" --headless --render-thread safe --audio-driver Dummy --fixed-fps 60 --path "$project" res://tests/qa_cpu_series/count_positive.tscn > "$d/R$rev-$run.log" 2>&1
  grep -aE '^POSITIVE_(CAST|GRID|TOTAL)' "$d/R$rev-$run.log"
 else
  timeout 1800 nice -n 15 taskset -c 0-2 prlimit --as=6442450944 -- "$g" --headless --render-thread safe --audio-driver Dummy --fixed-fps 60 --path "$project" res://tests/qa_cpu_series/painel.tscn -- --routes=vila,largo,canal,viaduto > "$d/R$rev-$run.log" 2>&1
  test "$(grep -ac '^EXEC_CENSUS ' "$d/R$rev-$run.log")" = 7
  grep -a '^EXEC_CENSUS ' "$d/R$rev-$run.log" | cut -c1-180
 fi
 ! grep -aq 'SCRIPT ERROR' "$d/R$rev-$run.log"
 date -uIseconds > "$d/R$rev-$run.finish"
done
