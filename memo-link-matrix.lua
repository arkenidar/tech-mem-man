-- memo-link-matrix.lua
-- memo-link + matrice di scope: la deallocazione avviene quando la colonna
-- di un link è tutta a 0 nelle righe delle radici (nessuna radice lo vede).
--
--   A[i][j] = 1  <=>  arco i -> j
--   R[i][j] = 1  <=>  i vede j (chiusura transitiva = scope)
--   link j è spazzatura  <=>  per ogni radice r: R[r][j] = 0
--
-- Le stesse regole incrementali (add/remove arco) di matrix-scope.lua si
-- applicano qui: cambiando un arco si aggiorna R solo sul "delta".

local names = { "R", "A", "B", "C", "D", "G", "X", "Y" }
local n = #names

local data = {
  R = "root",
  A = "payload-a",
  B = "payload-b",
  C = "payload-c",
  D = "payload-d",
  G = "payload-g",
  X = "payload-x",
  Y = "payload-y",
}

local roots = { "R" }

local function idx(name)
  for i, nm in ipairs(names) do
    if nm == name then
      return i
    end
  end
  error("nome sconosciuto: " .. tostring(name))
end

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

local function closure(A)
  local R = newMatrix()
  for i = 1, n do
    for j = 1, n do
      R[i][j] = A[i][j]
    end
    R[i][i] = 1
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

-- grafo dei link:
--   catena R -> A -> B -> C -> D
--   G è isolato "in entrata" (punta a B, ma nessuno punta a G)
--   X <-> Y è un ciclo scollegato
local adj = newMatrix()
adj[idx("R")][idx("A")] = 1
adj[idx("A")][idx("B")] = 1
adj[idx("B")][idx("C")] = 1
adj[idx("C")][idx("D")] = 1
adj[idx("G")][idx("B")] = 1
adj[idx("X")][idx("Y")] = 1
adj[idx("Y")][idx("X")] = 1

render(adj, "== memo-link: grafo dei link (adiacenza) ==")

local R = closure(adj)
render(R, "== scope (chiusura transitiva) ==")

-- regola di deallocazione: colonna tutta a 0 sulle righe delle radici
local function isVisible(R, j)
  for _, r in ipairs(roots) do
    if R[idx(r)][j] == 1 then
      return true
    end
  end
  return false
end

local freed = {}
for j = 1, n do
  if not isVisible(R, j) then
    freed[#freed + 1] = names[j]
    data[names[j]] = nil -- deallocato
  end
end

print("link liberati (nessuna radice li vede):", table.concat(freed, " "))

local alive = {}
for j = 1, n do
  if data[names[j]] ~= nil then
    alive[#alive + 1] = names[j] .. "(" .. tostring(data[names[j]]) .. ")"
  end
end
print("link vivi:", table.concat(alive, " "))
