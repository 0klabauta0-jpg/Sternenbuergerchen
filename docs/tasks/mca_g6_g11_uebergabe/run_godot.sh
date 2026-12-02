#!/usr/bin/env bash
# Reviewfixes 30.11.2026: einen Godot-Headless-Lauf seriell ausfuehren (immer nur EIN Godot-Prozess auf dem Rechner).
# Aufruf: run_godot.sh <worktree-pfad> <res-skriptpfad oder "--import"> [timeout_sekunden=900] [weitere godot-args...]
# Profil: frisches, isoliertes APPDATA je Lauf (Spielstaende des Nutzers bleiben unberuehrt).
# Ausgabe: volle Ausgabe in $OUT (wird am Ende genannt), auf stdout die letzten 40 Zeilen.
set -u
WT="$1"; SCRIPT="$2"; TMO="${3:-900}"; shift 3 2>/dev/null || shift $#
LOCK="/c/Users/bjoer/AppData/Local/Temp/sb_reviewfixes_godot.lock"
NAME="$(basename -- "${SCRIPT%.gd}" | tr -c 'A-Za-z0-9_-' '_')"; NAME="${NAME:-import}"
STAMP="$(date +%H%M%S)_$$"
PROFILE_WIN="C:\\Users\\bjoer\\AppData\\Local\\Temp\\sb_rf_profile_${NAME}_${STAMP}"
PROFILE_POSIX="/c/Users/bjoer/AppData/Local/Temp/sb_rf_profile_${NAME}_${STAMP}"
OUT="/c/Users/bjoer/AppData/Local/Temp/sb_rf_out_${NAME}_${STAMP}.txt"
waited=0
until mkdir "$LOCK" 2>/dev/null; do
  if [ $waited -ge 3600 ]; then echo "LOCK TIMEOUT nach ${waited}s ($LOCK, Inhaber: $(cat "$LOCK/owner" 2>/dev/null))"; exit 99; fi
  sleep 5; waited=$((waited+5))
done
echo "$WT $SCRIPT $(date)" > "$LOCK/owner"
trap 'rm -rf "$LOCK"' EXIT
mkdir -p "$PROFILE_POSIX"
export APPDATA="$PROFILE_WIN"
export POLISA_TEST_PROFILE="$PROFILE_WIN"
export SB_REVIEW2_USER_DIR="$PROFILE_WIN\Godot\app_userdata\Sternenbuergerchen"
cd "$WT" || exit 98
start=$(date +%s)
if [ "$SCRIPT" = "--import" ]; then
  timeout "$TMO" godot_console.exe --headless --path . --import "$@" > "$OUT" 2>&1
else
  timeout "$TMO" godot_console.exe --headless --path . -s "$SCRIPT" "$@" > "$OUT" 2>&1
fi
rc=$?
end=$(date +%s)
tail -n 40 "$OUT"
echo "RUN_GODOT exit=$rc dauer=$((end-start))s lockwartezeit=${waited}s ausgabe=$OUT"
exit $rc
