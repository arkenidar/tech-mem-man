-- gc.lua
-- Garbage collector "mark-and-sweep" su uno store a handle interi (id).
-- Gestione AUTOMATICA della memoria: niente deallocazione esplicita, niente raw pointers.
--
-- Il programma dichiara solo DUE cose:
--   1) le RADICI (le variabili "vive")       -> setRoot(name, id)
--   2) la FORMA del grafo (come i valori si  -> trace(value) => { id referenziati }
--      referenziano tra loro)
-- Poi collect() libera automaticamente tutto ciò che non è raggiungibile dalle radici,
-- INCLUSI I CICLI (che il reference counting non saprebbe recuperare).

local NULL = -1 -- riferimento nullo

local Memory = {}
Memory.__index = Memory

-- trace: value -> lista degli id referenziati da quel valore.
-- gcThreshold: (opzionale) soglia di slot vivi oltre la quale alloc() lancia
--              collect() automaticamente (come un vero GC).
function Memory:new(trace, gcThreshold)
  return setmetatable({
    store       = {},   -- id -> valore
    freeList    = {},   -- id riciclati
    nextId      = 1,    -- prossimo id
    roots       = {},   -- nome -> id (radici / variabili vive)
    trace       = trace or function() return {} end,
    gcThreshold = gcThreshold,
  }, self)
end

function Memory:alloc(value)
  -- auto-collect opzionale: raccogli prima di allocare se la soglia è superata
  if self.gcThreshold and self:liveCount() >= self.gcThreshold then
    self:collect()
  end
  local id = table.remove(self.freeList)
  if id == nil then
    id = self.nextId
    self.nextId = self.nextId + 1
  end
  self.store[id] = value
  return id
end

function Memory:get(id)
  local v = self.store[id]
  if v == nil then
    error("id inesistente/libero: " .. tostring(id))
  end
  return v
end

function Memory:setRoot(name, id)
  self.roots[name] = id
end

function Memory:clearRoot(name)
  self.roots[name] = nil
end

function Memory:liveCount()
  local n = 0
  for _ in pairs(self.store) do
    n = n + 1
  end
  return n
end

-- mark-and-sweep: marca (iterativamente) tutto il raggiungibile dalle radici,
-- poi libera il resto. Ritorna il numero di slot liberati.
function Memory:collect()
  local marked = {}

  -- FASE MARK
  for _, root in pairs(self.roots) do
    local stack = { root }
    while #stack > 0 do
      local id = table.remove(stack)
      if id ~= NULL and self.store[id] ~= nil and not marked[id] then
        marked[id] = true
        for _, child in ipairs(self.trace(self.store[id])) do
          table.insert(stack, child)
        end
      end
    end
  end

  -- FASE SWEEP
  local freed = 0
  for id in pairs(self.store) do
    if not marked[id] then
      self.store[id] = nil
      table.insert(self.freeList, id)
      freed = freed + 1
    end
  end
  return freed
end

-- ===========================================================================
-- Demo
-- ===========================================================================

-- il "trace" descrive la forma dei nodi: { value, next } referenzia `next`
local mm = Memory:new(function(node)
  if node.next ~= NULL then
    return { node.next }
  end
  return {}
end)

local function push(head, value)
  return mm:alloc({ value = value, next = head })
end

local function out(head)
  local cur = head
  while cur ~= NULL do
    local node = mm:get(cur)
    print(node.value)
    cur = node.next
  end
end

-- 1) lista radicata: 1 -> 2 -> 3
local list = NULL
for i = 3, 1, -1 do
  list = push(list, i)
end
mm:setRoot("list", list)
print("lista radicata:")
out(list) -- 1 2 3

-- 2) garbage NON radicato:
--    a) un nodo singolo
local g = push(NULL, 999)
--    b) un ciclo A <-> B (che il reference counting NON recupererebbe)
local c1 = mm:alloc({ value = "A", next = NULL })
local c2 = mm:alloc({ value = "B", next = c1 })
mm:get(c1).next = c2 -- chiude il ciclo

print(("prima del collect: %d slot vivi"):format(mm:liveCount()))

local freed = mm:collect()
print(("collect(): %d slot liberati"):format(freed))
print(("dopo il collect: %d slot vivi"):format(mm:liveCount()))

print("lista ancora viva:")
out(list) -- 1 2 3

-- 3) riassegna la radice: la vecchia lista diventa garbage
mm:setRoot("list", push(NULL, 7))
mm:collect()
print("dopo riassegnazione + collect:")
out(mm.roots.list) -- 7
print(("slot vivi: %d"):format(mm:liveCount()))
