# tech-mem-man

Esplorazione della **gestione della memoria** costruita su un unico concetto di base:
uno **store a handle interi** (id / link) al posto dei puntatori grezzi, con sopra
**diverse politiche di deallocazione**.

Tutti gli esempi sono autonomi e runnabili. Su Linux:

```sh
lua file.lua      # Lua 5.1 – 5.4
node mem-man.js                                    # JavaScript
gcc -Wall -Wextra -o handle handle.c && ./handle    # C
```

## Indice dei file

| File | Linguaggio | Politica di deallocazione | Quando libera | Cicli |
|---|---|---|---|---|
| `mem-man.js` | JS | reference counting (`{id,val}`) | immediata (`release`→0) | ❌ leak |
| `referencing.lua` | Lua | free manuale (id-handle) | esplicita | manuale |
| `gc.lua` | Lua | mark-and-sweep (tracing) | differita (`collect`) | ✅ |
| `epoch.lua` | Lua | a epoche (arena, bulk) | a fine scope | ✅ (scope-leak) |
| `memo-link.lua` | Lua | tracing sui link | differita (`collect`) | ✅ |
| `memo-link-rc.lua` | Lua | reference counting sui link | immediata | ❌ leak |
| `memo-link-inc.lua` | Lua | refcount + trial deletion | immediata + collect cicli | ✅ |
| `matrix-scope.lua` | Lua | matrice di adiacenza + chiusura transitiva | — (strumento di analisi) | ✅ |
| `memo-link-matrix.lua` | Lua | matrice di scope → deallocazione | su analisi (colonna a 0) | ✅ |
| `handle.c` | C | id-handle su malloc/free reali | esplicita (`mem_free`) | manuale |
| `compact.c` | C | free-list + compattazione (indirezione) | esplicita + `compact()` | manuale |
| `id-alloc.c` | C | allocatore di id a intervalli (merge/coalescenza) | su `free_id` (merge) | — |

## L'idea comune

Tutti gli esempi condividono lo stesso nucleo: **niente puntatori grezzi**, solo
**id interi** (o "link") che indicizzano uno store centrale. Cambia solo *chi decide
quando liberare*:

- **manuale** (`referencing.lua`) — decidi tu, esplicitamente.
- **reference counting** (`mem-man.js`, `memo-link-rc.lua`) — un contatore per
  oggetto; a 0 → free immediato. Costa un po' a ogni operazione ma è immediato;
  **non gestisce i cicli**.
- **tracing** (`gc.lua`, `memo-link.lua`) — percorri il grafo dalle radici e liberi
  ciò che non è raggiungibile. Gestisce i cicli ma è **differito** (pausa a `collect`).
- **a epoche** (`epoch.lua`) — liberi in blocco a fine scope. O(1) e deterministico,
  ma "scope-leak".
- **ibrido** (`memo-link-inc.lua`) — refcount (immediato) + trial deletion (walk
  locale sui sospetti cicli). È l'approccio di **Python / Bacon-Rajan**.
- **a matrice** (`matrix-scope.lua`, `memo-link-matrix.lua`) — reachability come
  **chiusura transitiva** di una matrice di adiacenza; lo *scope* è una riga;
  la *deallocazione* è una colonna tutta a 0 sulle righe delle radici. Regole
  incrementali per aggiunta e rimozione di archi.

## Verifica

```sh
bash run-all.sh    # esegue tutte le demo e verifica l'output atteso
```

oppure singolarmente, es. `lua gc.lua`, `node mem-man.js`, `gcc -o handle handle.c && ./handle`, `gcc -o compact compact.c && ./compact`.
