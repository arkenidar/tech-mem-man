-- matrix-scope.lua
-- Grafo come MATRICE DI ADIACENZA + reachability come chiusura transitiva,
-- con REGOLE INCREMENTALI di "visibility-scope".
--
--   A[i][j] = 1  <=>  arco i -> j
--   R[i][j] = 1  <=>  i "vede" j (esiste un cammino i -> ... -> j)
--   la riga i di R e' lo "scope" (insieme visibile) di i
--
-- Regola incrementale per AGGIUNGERE un arco u->v (senza ricalcolare la closure):
--   per ogni i che raggiunge u, e ogni j raggiungibile da v: R[i][j] = 1
--
-- (La RIMOZIONE di un arco e' il caso difficile: bisogna sapere se esiste un
--  cammino alternativo. Qui mostro la regola di aggiunta, che e' il delta "buono".)

local names = { "A", "B", "C", "D", "E" }
local n = #names

local function newMatrix()
  local M = {}
  for i = 1, n do
    M[i] = {}
    for j = 1, n do
      M[i][j] = 0
    end
  end
  return M
end

local function render(M, tag)
  print(tag)
  local header = "      "
  for _, nm in ipairs(names) do
    header = header .. nm .. " "
  end
  print(header)
  for i = 1, n do
    local row = "  " .. names[i] .. "   "
    for j = 1, n do
      row = row .. M[i][j] .. " "
    end
    print(row)
  end
  print()
end

-- chiusura transitiva riflessiva (Warshall): R[i][j]=1 <=> i raggiunge j
local function closure(A)
  local R = newMatrix()
  for i = 1, n do
    for j = 1, n do
      R[i][j] = A[i][j]
    end
    R[i][i] = 1 -- riflessiva: un nodo vede se stesso
  end
  for k = 1, n do
    for i = 1, n do
      for j = 1, n do
        if R[i][k] == 1 and R[k][j] == 1 then
          R[i][j] = 1
        end
      end
    end
  end
  return R
end

-- scope (insieme visibile) del nodo i
local function scope(R, i)
  local s = {}
  for j = 1, n do
    if R[i][j] == 1 then
      s[#s + 1] = names[j]
    end
  end
  return s
end

-- regola incrementale: aggiungi arco u->v, aggiorna R (solo il delta)
local function addEdge(R, u, v)
  local changes = {}
  for i = 1, n do
    if R[i][u] == 1 then -- i raggiunge u
      for j = 1, n do
        if R[v][j] == 1 and R[i][j] == 0 then -- v raggiunge j, nuovo cammino
          R[i][j] = 1
          changes[#changes + 1] = names[i] .. "->" .. names[j]
        end
      end
    end
  end
  return changes
end

-- raggiungibilità da un nodo sul grafo corrente (BFS)
local function reachableFrom(adj, src)
  local seen = {}
  local work = { src }
  seen[src] = true
  while #work > 0 do
    local u = table.remove(work)
    for v = 1, n do
      if adj[u][v] == 1 and not seen[v] then
        seen[v] = true
        table.insert(work, v)
      end
    end
  end
  return seen
end

-- regola incrementale per la RIMOZIONE di un arco u->v (il caso difficile):
-- solo i sorgenti che raggiungono u possono perdere raggiungibilità; per ognuno
-- ricalcoliamo (BFS) ciò che è ancora raggiungibile e azzeriamo il resto.
local function removeEdge(R, adj, u, v)
  adj[u][v] = 0
  local changes = {}
  for i = 1, n do
    if R[i][u] == 1 then -- i raggiungeva u: potenzialmente affetto
      local reach = reachableFrom(adj, i)
      for j = 1, n do
        if R[v][j] == 1 and R[i][j] == 1 and not reach[j] then
          R[i][j] = 0
          changes[#changes + 1] = names[i] .. "->" .. names[j]
        end
      end
    end
  end
  return changes
end

-- ===========================================================================
-- Demo
-- ===========================================================================
local adj = newMatrix()
local function edge(a, b)
  adj[a][b] = 1
end
edge(1, 2) -- A -> B
edge(1, 3) -- A -> C
edge(2, 3) -- B -> C
edge(3, 4) -- C -> D
edge(4, 5) -- D -> E
edge(5, 2) -- E -> B   (ciclo B->C->D->E->B)

render(adj, "== Grafo: matrice di adiacenza ==")

local R = closure(adj)
render(R, "== Reachability (chiusura transitiva) = visibilità ==")

print("scope di A:", table.concat(scope(R, 1), " "))
print("scope di B:", table.concat(scope(R, 2), " "))
print()

print("== Incrementale: aggiungo arco C -> A (senza ricalcolare la closure) ==")
local changes = addEdge(R, 3, 1)
print("celle cambiate (delta):", table.concat(changes, " "))
render(R, "nuova reachability:")
print("nuovo scope di B:", table.concat(scope(R, 2), " "))

-- ===========================================================================
-- Demo: rimozione incrementale di un arco (il caso difficile)
-- ===========================================================================
print()
print("== Rimozione incrementale: catena con scorciatoia ==")
local adj2 = newMatrix()
local function edge2(a, b)
  adj2[a][b] = 1
end
edge2(1, 2) -- A -> B
edge2(1, 3) -- A -> C
edge2(2, 3) -- B -> C (ponte per B)
edge2(3, 4) -- C -> D
edge2(4, 5) -- D -> E
local R2 = closure(adj2)
render(R2, "reachability iniziale:")

print("rimuovo l'arco B -> C (ponte):")
local removed = removeEdge(R2, adj2, 2, 3)
print("celle cambiate (delta):", table.concat(removed, " "))
render(R2, "reachability dopo la rimozione:")
print("scope di B ora:", table.concat(scope(R2, 2), " "))
