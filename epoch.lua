-- epoch.lua
-- Sistema di gestione memoria "a epoche" (region/arena-based):
-- la deallocazione non è per-oggetto né per-raggiungibilità, ma PER EPOCA, in blocco.
--
--   begin()        apre una nuova epoca (uno "scope" di allocazione)
--   alloc(value)   alloca dentro l'epoca corrente
--   escape(id)     promuove un oggetto all'epoca padre (sopravvive alla close())
--   close()        chiude l'epoca e libera IN BLOCCO tutti i suoi oggetti
--
-- Vantaggi: deterministico, zero pause, nessun tracing né contatore;
--           i cicli non sono un problema (l'epoca muore tutta insieme).
-- Trade-off: gli oggetti vivono fino alla fine dell'epoca ("scope leak").

local EpochMemory = {}
EpochMemory.__index = EpochMemory

function EpochMemory:new()
  return setmetatable({
    store    = {},    -- id -> valore
    freeList = {},    -- id riciclati
    nextId   = 1,     -- prossimo id
    epochs   = { { members = {} } },  -- stack di epoche; la prima è la "root"
  }, self)
end

function EpochMemory:begin()
  table.insert(self.epochs, { members = {} })
  return #self.epochs -- profondità corrente
end

function EpochMemory:alloc(value)
  local id = table.remove(self.freeList)
  if id == nil then
    id = self.nextId
    self.nextId = self.nextId + 1
  end
  self.store[id] = value
  self.epochs[#self.epochs].members[id] = true -- appartiene all'epoca corrente
  return id
end

function EpochMemory:get(id)
  local v = self.store[id]
  if v == nil then
    error("id inesistente/libero: " .. tostring(id))
  end
  return v
end

-- Promuove un oggetto all'epoca padre: sopravvivrà alla close() dell'epoca corrente.
function EpochMemory:escape(id)
  if #self.epochs < 2 then
    error("escape: nessuna epoca aperta sopra la root")
  end
  local top    = self.epochs[#self.epochs]
  local parent = self.epochs[#self.epochs - 1]
  if not top.members[id] then
    error("escape: l'id " .. tostring(id) .. " non appartiene all'epoca corrente")
  end
  top.members[id] = nil
  parent.members[id] = true
end

-- Chiude l'epoca corrente e libera in blocco i suoi oggetti.
-- Ritorna il numero di slot liberati.
function EpochMemory:close()
  if #self.epochs <= 1 then
    error("close: nessuna epoca aperta (solo la root)")
  end
  local top   = table.remove(self.epochs)
  local freed = 0
  for id in pairs(top.members) do
    self.store[id] = nil
    table.insert(self.freeList, id)
    freed = freed + 1
  end
  return freed
end

function EpochMemory:depth()
  return #self.epochs
end

function EpochMemory:liveCount()
  local n = 0
  for _ in pairs(self.store) do
    n = n + 1
  end
  return n
end

-- ===========================================================================
-- Demo / verifica
-- ===========================================================================
local m = EpochMemory:new()

-- 1) free di blocco
m:begin()
m:alloc({ value = "A" })
m:alloc({ value = "B" })
print("epoca 1: dopo 2 alloc, slot vivi =", m:liveCount())
print("epoca 1: close() ha liberato", m:close(), "slot; vivi =", m:liveCount())

-- 2) escape: un oggetto sopravvive all'epoca
m:begin()
local keep = m:alloc({ value = "KEEP" })
m:alloc({ value = "TMP" })
m:escape(keep)
m:close()
print("epoca 2: dopo close() con escape, vivi =", m:liveCount(),
      "| KEEP =", m:get(keep).value)

-- 3) epoche annidate
m:begin()
m:alloc({ value = "X" })
m:begin()
m:alloc({ value = "Y" })
print("annidate: profondità =", m:depth(), "| vivi =", m:liveCount())
m:close()
print("dopo close() interna: vivi =", m:liveCount())
m:close()
print("dopo close() esterna: vivi =", m:liveCount())

-- 4) riuso degli id
m:begin()
local z = m:alloc({ value = "Z" })
m:close()
local z2 = m:alloc({ value = "ZZ" })
print("riuso id:", z2, "(id appena liberato:", z .. ")")
