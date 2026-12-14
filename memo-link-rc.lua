-- memo-link-rc.lua
-- "memo-link" con REACHABILITY IMMEDIATA via reference counting (in-degree).
-- Gestione dei link raggiungibili/irraggiungibili nel modo più semplice ed
-- efficiente: un contatore intero per link.
--
--   malloc(value)   alloca un link (conteggio 0: "flottante")
--   link(a, b)      a referenzia b  ->  count[b] += 1        O(1)
--   root(name, id)  radice          ->  count[id] += 1       O(1)
--   unroot(name)    togli radice    ->  cascata di free      immediata
--
-- Vantaggi: O(1) per operazione, free IMMEDIATO (niente collect(), niente pause),
--           un solo intero per link.
-- Limite: i cicli mantengono il conteggio >= 1 e non vengono liberati (leak).

local RC = {}
RC.__index = RC

function RC:new()
  return setmetatable({
    data = {}, refs = {}, count = {},
    roots = {}, freeList = {}, nextId = 1,
  }, self)
end

function RC:malloc(value)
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

function RC:get(id)
  local v = self.data[id]
  if v == nil then error("link inesistente/libero: " .. tostring(id)) end
  return v
end

function RC:link(from, to)
  table.insert(self.refs[from], to)
  self.count[to] = (self.count[to] or 0) + 1
end

function RC:root(name, id)
  self.roots[name] = id
  self.count[id] = (self.count[id] or 0) + 1
end

function RC:unroot(name)
  local id = self.roots[name]
  self.roots[name] = nil
  if id ~= nil then
    self:release(id)
  end
end

-- decrementa il conteggio; se arriva a 0 libera subito e a cascata (iterativo)
function RC:release(id)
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
      end
    end
  end
end

function RC:liveCount()
  local n = 0
  for _ in pairs(self.data) do
    n = n + 1
  end
  return n
end

-- ===========================================================================
-- Demo / verifica
-- ===========================================================================
local m = RC:new()

-- 1) lista: deallocazione immediata a cascata (niente collect, niente pause)
local n3 = m:malloc({ value = "3" })
local n2 = m:malloc({ value = "2" })
local n1 = m:malloc({ value = "1" })
local head = m:malloc({ value = "head" })
m:link(head, n1)
m:link(n1, n2)
m:link(n2, n3)
m:root("list", head)
print("lista radicata: vivi =", m:liveCount())

m:unroot("list")
print("dopo unroot: vivi =", m:liveCount(), "(free immediato, senza collect)")

-- 2) ciclo: il limite noto del reference counting
local c1 = m:malloc({ value = "c1" })
local c2 = m:malloc({ value = "c2" })
m:link(c1, c2)
m:link(c2, c1)
m:root("cycle", c1)
print("ciclo radicato: vivi =", m:liveCount())
m:unroot("cycle")
print("dopo unroot del ciclo: vivi =", m:liveCount(), "(LEAK: il ciclo non si libera)")
