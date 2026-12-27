#!/usr/bin/env bash
# Teste de dois processos: servidor em segundo plano e cliente ~8 s depois. GODOT=<binário> bash tools/testa_rede.sh test_estacao_rede
cd "$(dirname "$0")/.."
S=${SAIDA:-$(mktemp -d)}; mkdir -p "$S"
timeout 110 "$GODOT" --headless --path . --fixed-fps 60 -s "res://tests/$1.gd" -- servidor > "$S/$1.srv.log" 2>&1 &
sleep "${ESPERA:-8}"
timeout 100 "$GODOT" --headless --path . --fixed-fps 60 -s "res://tests/$1.gd" -- cliente > "$S/$1.cli.log" 2>&1
wait
grep -hE "PASS|FAIL|^SCRIPT ERROR|^ERROR.*(RPC|rpc)" "$S/$1.srv.log" "$S/$1.cli.log" | sort | uniq -c
