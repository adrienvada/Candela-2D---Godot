#!/bin/bash
# Deux jeux qui se jouent en réseau sur cette machine, sans fenêtre. reseau.sh [aller en ms] [gigue] [pertes en %]
# BRUTAL=1 : à la fin, le client disparaît sans prévenir ; l'hôte doit s'en apercevoir.
cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}; port=$((7800 + RANDOM % 500)); d=$(mktemp -d); adresse=127.0.0.1:$port
if [ -n "$1" ]; then python3 tests/liaison.py $((port + 1000)) $port "$1" "${2:-0}" "${3:-0}" & liaison=$!; adresse=127.0.0.1:$((port + 1000)); fi
"$GODOT" --headless --path . res://tests/reseau.tscn -- hote --port=$port > "$d/hote" 2>&1 & h=$!
"$GODOT" --headless --path . res://tests/reseau.tscn -- client --port=$port $adresse > "$d/client" 2>&1 & c=$!
( sleep 75; kill $h $c 2>/dev/null && echo "ÉCHEC  plus de 75 s : arrêté" ) & garde=$!   # un jeu bloqué ne bloque pas la suite
wait $c; c=$?; [ -n "$BRUTAL" ] && c=0
wait $h; h=$?; { pkill -P $garde; kill $garde $liaison; wait; } 2>/dev/null
grep -hE "ÉCHEC|échec|SCRIPT ERROR|at: .*gd:|ok .*(écart|touche|encaisse|apprend)" "$d/hote" "$d/client"; rm -r "$d"; exit $((h + c))
