-- referencing.lua
-- Lista concatenata costruita su un MemoryManager a handle interi (id),
-- senza puntatori/riferimenti grezzi: i collegamenti tra nodi sono id interi,
-- non riferimenti diretti a tabelle.
-- Il valore -1 rappresenta il riferimento nullo (fine lista / lista vuota).

-- ===========================================================================
-- MemoryManager: gestione della memoria tramite id interi (handle)
-- ===========================================================================
local MemoryManager = {}
MemoryManager.__index = MemoryManager

function MemoryManager:new()
  return setmetatable({ store = {}, freeList = {}, nextId = 1 }, self)
end

-- Alloca un nuovo slot e ritorna il suo id intero.
function MemoryManager:alloc(value)
  local id = table.remove(self.freeList)
  if id == nil then
    id = self.nextId
    self.nextId = self.nextId + 1
  end
  self.store[id] = value
  return id
end

-- Restituisce il valore dello slot, con validazione.
function MemoryManager:get(id)
  local slot = self.store[id]
  if slot == nil then
    error("id inesistente/libero: " .. tostring(id))
  end
  return slot
end

-- Libera uno slot; l'id torna disponibile (free-list) per il riuso.
function MemoryManager:free(id)
  if self.store[id] == nil then
    return -- già libero
  end
  self.store[id] = nil
  table.insert(self.freeList, id)
end

-- ===========================================================================
-- Lista concatenata su id interi
-- ===========================================================================
local NULL = -1 -- id "nullo": fine lista / lista vuota

-- Crea una lista vuota (ritorna l'id nullo).
local function list_new()
  return NULL
end

-- Inserisce un valore in testa; ritorna il nuovo head (id).
local function list_push(mm, head, value)
  return mm:alloc({ value = value, next = head })
end

-- Scorre e stampa i valori (equivalente dell'originale `out`).
local function list_out(mm, head)
  local cur = head
  while cur ~= NULL do
    local node = mm:get(cur)
    print(node.value)
    cur = node.next
  end
end

-- Numero di elementi.
local function list_len(mm, head)
  local n = 0
  local cur = head
  while cur ~= NULL do
    n = n + 1
    cur = mm:get(cur).next
  end
  return n
end

-- Rimuove il primo elemento con value == target trovato scorrendo la lista.
-- Ritorna il nuovo head (cambia solo se si rimuove la testa).
local function list_remove(mm, head, target)
  local prev = NULL
  local cur = head
  while cur ~= NULL do
    local node = mm:get(cur)
    if node.value == target then
      local next = node.next -- salvato prima della free
      if prev == NULL then
        head = next -- rimozione della testa
      else
        mm:get(prev).next = next -- "scavalca" il nodo rimosso
      end
      mm:free(cur) -- deallocazione + riciclo dell'id
      return head
    end
    prev = cur
    cur = node.next
  end
  return head -- non trovato
end

-- ===========================================================================
-- Demo / verifica
-- ===========================================================================
local mm = MemoryManager:new()

-- lista vuota
local list1 = list_new()
list_out(mm, list1) -- (non stampa nulla)

-- lista con un solo elemento (poi liberata: gestione manuale della memoria)
list1 = list_push(mm, list1, 100)
list_out(mm, list1) -- 100
list1 = list_remove(mm, list1, 100) -- rimuove e libera l'id (torna in free-list)

-- costruisce 1 -> 2 -> 3 -> 4 -> 5 (equivalente all'originale annidato)
for i = 5, 1, -1 do
  list1 = list_push(mm, list1, i)
end
list_out(mm, list1) -- 1 2 3 4 5
assert(list_len(mm, list1) == 5)

-- rimozione di un elemento interno (3) trovato scorrendo la lista
list1 = list_remove(mm, list1, 3)
list_out(mm, list1) -- 1 2 4 5
assert(list_len(mm, list1) == 4)

-- rimozione della testa (1)
list1 = list_remove(mm, list1, 1)
list_out(mm, list1) -- 2 4 5
assert(list_len(mm, list1) == 3)

-- stato del manager: gli id rimossi (3 e 5) sono nella free-list
print("--- stato del manager ---")
for id, node in pairs(mm.store) do
  print(("  slot[%d] = { value = %s, next = %d }"):format(id, tostring(node.value), node.next))
end
print("  free = {" .. table.concat(mm.freeList, ", ") .. "}")
print("  nextId = " .. mm.nextId)

-- riuso degli id: una nuova allocazione riusa un id liberato (il 5)
list1 = list_push(mm, list1, 99)
list_out(mm, list1) -- 99 2 4 5
print("  nuovo head id = " .. list1)
