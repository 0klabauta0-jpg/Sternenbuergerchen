#!/usr/bin/env bash
# batch.sh <label> <listfile>  -> summary in $S/sum_<label>.txt
S="$(cd "$(dirname "$0")" && pwd)"
WT="${WT:-$(cd "$S/../../.." && pwd)}"
LABEL="$1"; LIST="$2"; SUM="$S/sum_$LABEL.txt"; : > "$SUM"
echo "HEAD $(cd $WT && git rev-parse --short HEAD) dirty=$(cd $WT && git status --short | grep -v '^??' | wc -l) $(date)" >> "$SUM"
while read -r name; do
  [ -z "$name" ] && continue
  out=$(bash "$S/run_godot.sh" "$WT" "res://scripts/tests/$name.gd" 900 2>&1)
  rc=$(echo "$out" | grep -o 'RUN_GODOT exit=[0-9]*' | tail -1)
  dur=$(echo "$out" | grep -o 'dauer=[0-9]*s' | tail -1)
  file=$(echo "$out" | grep -o 'ausgabe=.*' | tail -1 | cut -d= -f2)
  cnt=$(grep -a -i -E '([0-9]+ */ *[0-9]+)|checks|passed|failures|PASS|FAIL|RESULT' "$file" 2>/dev/null | grep -a -v -E '^\s*(PASS|OK)[: ]' | tail -2 | tr '\n' '|' | cut -c1-260)
  nf=$(grep -a -c -E '^\s*FAIL' "$file" 2>/dev/null)
  ne=$(grep -a -c -E 'SCRIPT ERROR|Parse Error|Invalid (call|access|get|set)' "$file" 2>/dev/null)
  echo "$name | $rc $dur | FAILzeilen=$nf scriptfehler=$ne | $cnt" >> "$SUM"
done < "$LIST"
echo "FERTIG $(date)" >> "$SUM"
