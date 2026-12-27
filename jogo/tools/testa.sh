#!/usr/bin/env bash
# Roda os testes de um processo (todos, ou os nomes dados), 3 por vez, e resume. Os de rede (2-3 processos) ficam fora.
#   GODOT=<binário> SAIDA=<pasta dos logs> bash tools/testa.sh [test_x test_y ...]
cd "$(dirname "$0")/.."
export GODOT=${GODOT:-godot} SAIDA=${SAIDA:-$(mktemp -d)}
mkdir -p "$SAIDA"
REDE='test_rede|test_bicho_rede|test_pvp|test_sala_sobrev|test_dedicado|test_estacao_rede'
if [ $# -gt 0 ]; then lista="$*"; else lista=$(ls tests/test_*.gd | xargs -n1 basename | sed 's/\.gd$//' | grep -vxE "$REDE"); fi
um() {  # erro de script trava o teste no meio: o limite de tempo corta
	local ini=$SECONDS
	timeout "${LIMITE:-150}" "$GODOT" --headless --path . --fixed-fps 60 -s "res://tests/$1.gd" > "$SAIDA/$1.log" 2>&1
	local r=$?
	local e; e=$(grep -cE '^SCRIPT ERROR' "$SAIDA/$1.log")
	local f; f=$(grep -E '^FALHA' "$SAIDA/$1.log" | head -4 | tr '\n' '|')
	[ $r -eq 0 ] && [ "$e" -eq 0 ] && s=ok || s=RUIM
	echo "$s $1 saida=$r erros=$e $((SECONDS - ini))s $f"
}
export -f um
echo $lista | tr ' ' '\n' | xargs -P "${JUNTOS:-3}" -I{} bash -c 'um {}'
