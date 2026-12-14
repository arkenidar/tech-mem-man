// mem-man.js
// Gestione della memoria basata su ID interi (handle) invece di puntatori grezzi.
// Ogni riferimento ha forma { id, val }.
// La deallocazione è automatica: quando il refCount di uno slot arriva a 0,
// lo slot viene liberato e il suo id torna disponibile (free-list).

'use strict';

class MemoryManager {
  constructor() {
    this.slots  = [];   // slots[id] = { value, refCount } | null (slot libero)
    this.free   = [];   // free-list: id liberati, da riusare
    this.nextId = 1;    // prossimo id da assegnare (parte da 1)
  }

  // Alloca un nuovo slot e ritorna un riferimento { id, val }.
  alloc(value) {
    const id = this.free.pop() ?? this.nextId++;
    this.slots[id] = { value, refCount: 1 };
    return { id, val: value };
  }

  // Crea un secondo riferimento allo stesso slot (refCount +1).
  ref(h) {
    const slot = this.slots[h.id];
    if (!slot) throw new Error(`riferimento a id inesistente/libero: ${h.id}`);
    slot.refCount++;
    return { id: h.id, val: slot.value };
  }

  // Rilascia un riferimento; a refCount 0 lo slot viene deallocato automaticamente.
  release(h) {
    const slot = this.slots[h.id];
    if (!slot) return;   // già libero: nessun effetto
    if (--slot.refCount === 0) {
      this.slots[h.id] = null;   // deallocazione automatica
      this.free.push(h.id);      // riciclo dell'id
    }
  }

  // Legge il valore di uno slot, con validazione.
  get(h) {
    const slot = this.slots[h.id];
    if (!slot) throw new Error(`riferimento a id inesistente/libero: ${h.id}`);
    return slot.value;
  }

  // Snapshot dello stato interno, per ispezione e test.
  dump() {
    return {
      slots:  this.slots.map((s) => (s ? { value: s.value, refCount: s.refCount } : null)),
      free:   [...this.free],
      nextId: this.nextId,
    };
  }
}

module.exports = MemoryManager;

// ---- Demo / verifica ----
if (require.main === module) {
  const assert = require('node:assert');

  const mm = new MemoryManager();

  // 1) alloc -> nuovo id 1
  const a = mm.alloc([1, 2, 3]);
  assert.deepStrictEqual(a, { id: 1, val: [1, 2, 3] });
  console.log('alloc:', a);

  // 2) ref -> secondo riferimento allo stesso slot
  const b = mm.ref(a);
  assert.deepStrictEqual(b, { id: 1, val: [1, 2, 3] });
  console.log('ref :', b, '(refCount ora 2)');

  // 3) get
  assert.deepStrictEqual(mm.get(a), [1, 2, 3]);

  // 4) release di un riferimento: refCount 2 -> 1, slot ancora vivo
  mm.release(a);
  assert.deepStrictEqual(mm.get(b), [1, 2, 3]);
  console.log('dopo release(a): ancora vivo ->', mm.dump());

  // 5) release dell'ultimo riferimento: refCount 0 -> deallocazione automatica
  mm.release(b);
  console.log('dopo release(b): deallocato ->', mm.dump());
  assert.strictEqual(mm.slots[1], null);

  // 6) riuso dell'id 1
  const c = mm.alloc('x');
  assert.deepStrictEqual(c, { id: 1, val: 'x' });
  console.log('riuso id 1:', c);

  console.log('\nTutto ok ✅');
}

