-- memo-link-inc.lua
-- "memo-link" con reachability via GRAPH-WALKING, ma EFFICIENTE grazie
-- all'INCREMENTAL-DELTA:
--
--   1) reference counting = il "delta" incrementale: O(1) per ogni cambio,
--      free immediato quando il conteggio arriva a 0.
--   2) trial deletion = graph-walking SOLO sui "candidati" (i link il cui
--      conteggio è sceso ma non è arrivato a 0, cioè sospetti membri di cicli).
--      Non si percorre MAI tutto il grafo: solo il piccolo sotto-grafo sospetto.
--
-- Risultato: correttezza del tracing (i cicli vengono trovati) + efficienza
-- del reference counting (niente pause, niente walk globali).

local MemoLinkInc = {}
MemoLinkInc.__index = MemoLinkInc

function MemoLinkInc:new()
  return setmetatable({
    data = {}, refs = {}, count = {},       -- id -> payload / out-edges / in-degree
    roots = {}, freeList = {}, nextId = 1,
    candidates = {},                        -- sospetti membri di cicli
  }, self)
end

function MemoLinkInc:malloc(value)
  local id = table.remove(self.freeList)
  if id == nil then
    id = self.nextId
    self.nextId = self.nextId + 1
  end
  self.data[id] = value
  self.refs[id] = {}
  self.count[id] = 0 -- flottante: va linkato o radicato
  return id
end

function MemoLinkInc:get(id)
  local v = self.data[id]
  if v == nil then error("link inesistente/libero: " .. tostring(id)) end
  return v
end

function MemoLinkInc:link(from, to)
  table.insert(self.refs[from], to)
  self.count[to] = (self.count[to] or 0) + 1
end

function MemoLinkInc:root(name, id)
  self.roots[name] = id
  self.count[id] = (self.count[id] or 0) + 1
end

function MemoLinkInc:unroot(name)
  local id = self.roots[name]
  self.roots[name] = nil
  if id ~= nil then
    self:release(id)
  end
end

-- decrementa; a 0 free immediato (delta); se resta > 0, segna come candidato ciclo
function MemoLinkInc:release(id)
  local work = { id }
  while #work > 0 do
    local cur = table.remove(work)
    if self.data[cur] ~= nil then
      local c = (self.count[cur] or 0) - 1
      self.count[cur] = c
      if c <= 0 then
        self.data[cur] = nil
        for _, child in ipairs(self.refs[cur] or {}) do
          table.insert(work, child)
        end
        self.refs[cur] = nil
        self.count[cur] = nil
        table.insert(self.freeList, cur)
      else
        self.candidates[cur] = true -- sospetto ciclo
      end
    end
  end
end

-- libera un link noto-spazzatura, propagando la cascata ai figli (iterativo)
function MemoLinkInc:forceFree(g)
  local work = { g }
  while #work > 0 do
    local cur = table.remove(work)
    if self.data[cur] ~= nil then
      local children = self.refs[cur] or {}
      self.data[cur] = nil
      self.refs[cur] = nil
      self.count[cur] = nil
      table.insert(self.freeList, cur)
      for _, c in ipairs(children) do
        if self.data[c] ~= nil then
          self.count[c] = (self.count[c] or 0) - 1
          if self.count[c] <= 0 then
            table.insert(work, c)
          end
        end
      end
    end
  end
end

-- graph-walking LOCALE (trial deletion) sui soli candidati.
function MemoLinkInc:collectCycles()
  local list = {}
  for id in pairs(self.candidates) do
    list[#list + 1] = id
  end
  self.candidates = {}

  for _, R in ipairs(list) do
    if self.data[R] ~= nil then
      -- 1) trial-delete: walk da R, sottraendo gli archi interni (delta locale)
      local S = {}
      local work = { R }
      while #work > 0 do
        local u = table.remove(work)
        if self.data[u] ~= nil and not S[u] then
          S[u] = true
          for _, v in ipairs(self.refs[u] or {}) do
            self.count[v] = (self.count[v] or 0) - 1
            table.insert(work, v)
          end
        end
      end

      -- 2) sources = nodi con riferimenti esterni (count > 0 dopo il trial)
      local live, liveWork = {}, {}
      for u in pairs(S) do
        if (self.count[u] or 0) > 0 then
          live[u] = true
          table.insert(liveWork, u)
        end
      end

      -- 3) propaga la "vita" dai sources
      while #liveWork > 0 do
        local u = table.remove(liveWork)
        for _, v in ipairs(self.refs[u] or {}) do
          if S[v] and not live[v] then
            live[v] = true
            table.insert(liveWork, v)
          end
        end
      end

      -- 4) restore: annulla il trial
      for u in pairs(S) do
        for _, v in ipairs(self.refs[u] or {}) do
          self.count[v] = (self.count[v] or 0) + 1
        end
      end

      -- 5) free dei nodi non-vivi (spazzatura)
      for u in pairs(S) do
        if not live[u] then
          self:forceFree(u)
        end
      end
    end
  end
end

function MemoLinkInc:liveCount()
  local n = 0
  for _ in pairs(self.data) do
    n = n + 1
  end
  return n
end

function MemoLinkInc:candidateCount()
  local n = 0
  for _ in pairs(self.candidates) do
    n = n + 1
  end
  return n
end

-- ===========================================================================
-- Demo / verifica
-- ===========================================================================
local m = MemoLinkInc:new()

-- 1) aciclico: free immediato (reference counting puro, nessun graph-walk)
local n3 = m:malloc({ value = "3" })
local n2 = m:malloc({ value = "2" })
local n1 = m:malloc({ value = "1" })
local head = m:malloc({ value = "head" })
m:link(head, n1)
m:link(n1, n2)
m:link(n2, n3)
m:root("list", head)
m:unroot("list")
print("1) lista: dopo unroot vivi =", m:liveCount(), "(free immediato)")

-- 2) ciclo non raggiungibile: trovato dal trial deletion
local c1 = m:malloc({ value = "c1" })
local c2 = m:malloc({ value = "c2" })
m:link(c1, c2)
m:link(c2, c1)
m:root("cycle", c1)
m:unroot("cycle")
print("2) ciclo: candidati =", m:candidateCount(), "| vivi =", m:liveCount())
m:collectCycles()
print("2) dopo collectCycles: vivi =", m:liveCount(), "(ciclo raccolto)")

-- 3) ciclo RAGGIUNGIBILE: non deve essere raccolto (correttezza)
local d1 = m:malloc({ value = "d1" })
local d2 = m:malloc({ value = "d2" })
m:link(d1, d2)
m:link(d2, d1)
m:root("live_cycle", d1)
m:collectCycles()
print("3) ciclo radicato: vivi =", m:liveCount(), "(sopravvive)")

-- 4) ciclo ri-radicato dopo essere stato candidato: soundness
m:unroot("live_cycle")   -- d1 diventa candidato
m:root("live_cycle", d1) -- ri-radicato
m:collectCycles()
print("4) ciclo ri-radicato: vivi =", m:liveCount(), "(sopravvive)")

