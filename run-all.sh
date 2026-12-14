#!/usr/bin/env bash
# Mini-suite di test: esegue tutte le demo e verifica una stringa attesa nell'output.
set -u
cd "$(dirname "$0")"

pass=0
fail=0

check() {
  local name="$1"
  local cmd="$2"
  local expected="$3"
  local out code
  out=$(eval "$cmd" 2>&1)
  code=$?
  if [ "$code" -eq 0 ] && printf '%s' "$out" | grep -qF "$expected"; then
    echo "PASS  $name"
    pass=$((pass + 1))
  else
    echo "FAIL  $name (exit $code)"
    printf '%s\n' "$out" | sed -n '1,15p'
    fail=$((fail + 1))
  fi
}

check "mem-man.js       (refcount JS)"         "node mem-man.js"           "Tutto ok"
check "referencing.lua  (free manuale)"        "lua referencing.lua"        "nuovo head id"
check "gc.lua           (mark-and-sweep)"      "lua gc.lua"                 "slot vivi: 1"
check "epoch.lua        (a epoche)"            "lua epoch.lua"              "riuso id"
check "memo-link.lua    (tracing sui link)"    "lua memo-link.lua"          "lista viva"
check "memo-link-rc.lua (refcount sui link)"   "lua memo-link-rc.lua"       "LEAK"
check "memo-link-inc.lua(refcount + trial)"    "lua memo-link-inc.lua"      "sopravvive"
check "matrix-scope.lua (matr. add/remove)"    "lua matrix-scope.lua"       "scope di B ora"
check "memo-link-matrix.lua(scope -> dealloc)" "lua memo-link-matrix.lua"   "R(root)"
check "handle.c          (id-handle in C)"     "gcc -Wall -Wextra -o handle handle.c && ./handle" "fine demo"
check "compact.c         (free-list + compatt.)" "gcc -Wall -Wextra -o compact compact.c && ./compact" "compattato"
check "id-alloc.c        (id a intervalli)"     "gcc -Wall -Wextra -o id-alloc id-alloc.c && ./id-alloc" "MERGE"

echo
echo "Risultato: $pass passati, $fail falliti"
[ "$fail" -eq 0 ]
