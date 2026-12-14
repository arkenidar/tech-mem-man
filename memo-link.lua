-- memo-link.lua
-- "memo-link": gestione memoria dove ogni allocazione è associata a un "link"
-- (un handle leggero), e la memoria viene liberata automaticamente quando il
-- link diventa irraggiungibile dalle radici.
--
--   malloc(value)    alloca i dati E associa un link -> ritorna l'id del link
--   link(a, b)       "associa": il link a referenzia il link b (grafo dei link)
--   root(name, id)   dichiara un link radice (vivo)
--   collect()        free() automatico dei dati dei link non raggiungibili
--
-- Novità rispetto a gc.lua: si traccia il GRAFO DEI LINK (leggero), non i dati.
-- I dati sono solo il "payload" attaccato a un link.

local MemoLink = {}
MemoLink.__index = MemoLink

function MemoLink:new()
  return setmetatable({
    data     = {},   -- id(link) -> payload
    refs     = {},   -- id(link) -> { altri id link referenziati }
    freeList = {},   -- id riciclati
    nextId   = 1,
    roots    = {},   -- nome -> id(link)
  }, self)
end

-- alloca i dati e associa loro un link (ritorna l'id del link)
function MemoLink:malloc(value)
  local id = table.remove(self.freeList)
  if id == nil then
    id = self.nextId
    self.nextId = self.nextId + 1
  end
  self.data[id] = value
  self.refs[id] = {} -- il link parte senza riferimenti
  return id
end

-- associa due link: `from` ora referenzia `to`
function MemoLink:link(from, to)
  if self.data[from] == nil then
    error("link: link inesistente/libero " .. tostring(from))
  end
  table.insert(self.refs[from], to)
end

function MemoLink:root(name, id)
  self.roots[name] = id
end

function MemoLink:clearRoot(name)
  self.roots[name] = nil
end

function MemoLink:get(id)
  local v = self.data[id]
  if v == nil then
    error("link inesistente/libero: " .. tostring(id))
  end
  return v
end

-- free() automatico: libera i dati dei link non raggiungibili dalle radici.
-- Ritorna il numero di link liberati.
function MemoLink:collect()
  local marked = {}

  -- MARK: parti dalle radici e segui i link (grafo dei riferimenti)
  for _, root in pairs(self.roots) do
    local stack = { root }
    while #stack > 0 do
      local id = table.remove(stack)
      if self.data[id] ~= nil and not marked[id] then
        marked[id] = true
        for _, child in ipairs(self.refs[id] or {}) do
          table.insert(stack, child)
        end
      end
    end
  end

  -- SWEEP: free dei link (e dei loro dati) non marcati
  local freed = 0
  for id in pairs(self.data) do
    if not marked[id] then
      self.data[id] = nil
      self.refs[id] = nil
      table.insert(self.freeList, id)
      freed = freed + 1
    end
  end
  return freed
end

function MemoLink:liveCount()
  local n = 0
  for _ in pairs(self.data) do
    n = n + 1
  end
  return n
end

-- ===========================================================================
-- Demo / verifica
-- ===========================================================================
local m = MemoLink:new()

-- lista di link: head -> 1 -> 2 -> 3
local n3 = m:malloc({ value = "3" })
local n2 = m:malloc({ value = "2" })
local n1 = m:malloc({ value = "1" })
local head = m:malloc({ value = "head" })
m:link(head, n1)
m:link(n1, n2)
m:link(n2, n3)
m:root("list", head)

-- garbage 1: una catena non raggiungibile (g1 -> g2)
local g1 = m:malloc({ value = "g1" })
local g2 = m:malloc({ value = "g2" })
m:link(g1, g2)

-- garbage 2: un ciclo non raggiungibile (c1 <-> c2)
local c1 = m:malloc({ value = "c1" })
local c2 = m:malloc({ value = "c2" })
m:link(c1, c2)
m:link(c2, c1)

print("prima del collect:", m:liveCount(), "link vivi")
print("collect() ha liberato", m:collect(), "link; restano", m:liveCount())

print("lista viva:", m:get(head).value, "->", m:get(n1).value,
      "->", m:get(n2).value, "->", m:get(n3).value)
