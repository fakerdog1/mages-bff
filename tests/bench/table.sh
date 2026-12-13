#!/bin/bash
# table.sh <label> <dir> <name> [setup.lua]   -> one line per scenario: invited at once / late / no
S="$(cd "$(dirname "$0")" && pwd)"; export SCEN="${SCEN:-$S/scen.lua}"
N=$(lua5.1 -e 'print(#dofile(os.getenv("SCEN")))')
for i in $(seq 1 $N); do
  r=$(ONE=$i lua5.1 $S/run.lua "$2" "$3" $4 2>&1 | tail -1)
  echo "$1	$i	$r"
done
