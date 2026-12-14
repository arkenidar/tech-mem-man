/* id-alloc.c
 * Allocatore di id a INTERVALLI liberi con coalescenza (merge).
 *
 *   - alloc_id(): prende l'id libero più basso da un intervallo,
 *                 altrimenti autoincrement (next_id++).
 *   - free_id():  restituisce l'id e lo MERGE con gli intervalli adiacenti.
 *
 * Il merge degli intervalli adiacenti È la compattazione/deframmentazione
 * dello SPAZIO DEGLI ID: i liberi restano raggruppati in intervalli contigui.
 * (È il cuore del buddy allocator / idr di Linux; gli intervalli sono le "slab".)
 *
 * Compila:  gcc -Wall -Wextra -o id-alloc id-alloc.c
 */

#include <stdio.h>

#define MAX_INTERVALS 256

typedef struct {
    int start, end; /* intervallo chiuso [start, end] */
} Interval;

static Interval intervals[MAX_INTERVALS];
static int      icount = 0;
static int      next_id = 1; /* autoincrement quando non ci sono id liberi */

int alloc_id(void) {
    if (icount > 0) {
        /* prendi il più basso id libero (primo intervallo) */
        int id = intervals[0].start;
        intervals[0].start++;
        if (intervals[0].start > intervals[0].end) {
            /* intervallo esaurito: rimuovilo */
            for (int k = 0; k < icount - 1; k++) {
                intervals[k] = intervals[k + 1];
            }
            icount--;
        }
        return id;
    }
    return next_id++; /* nessun libero: autoincrement */
}

void free_id(int id) {
    /* guardia: se è già libero, non fare nulla (no double-free) */
    for (int i = 0; i < icount; i++) {
        if (id >= intervals[i].start && id <= intervals[i].end) {
            return;
        }
    }

    /* 1) inserisci [id, id] mantenendo l'ordine per start */
    int pos = 0;
    while (pos < icount && intervals[pos].start < id) {
        pos++;
    }
    for (int k = icount; k > pos; k--) {
        intervals[k] = intervals[k - 1];
    }
    intervals[pos].start = id;
    intervals[pos].end = id;
    icount++;

    /* 2) coalesce: unisci gli intervalli adiacenti (merge = compattazione) */
    int write = 0;
    for (int read = 0; read < icount; read++) {
        if (write > 0 && intervals[write - 1].end + 1 >= intervals[read].start) {
            if (intervals[read].end > intervals[write - 1].end) {
                intervals[write - 1].end = intervals[read].end;
            }
        } else {
            intervals[write] = intervals[read];
            write++;
        }
    }
    icount = write;
}

void dump(const char *tag) {
    printf("%s intervalli liberi: ", tag);
    if (icount == 0) {
        printf("(nessuno)");
    }
    for (int i = 0; i < icount; i++) {
        if (intervals[i].start == intervals[i].end) {
            printf("[%d] ", intervals[i].start);
        } else {
            printf("[%d..%d] ", intervals[i].start, intervals[i].end);
        }
    }
    printf("  (next_id=%d)\n", next_id);
}

int main(void) {
    printf("== allocazione (autoincrement) ==\n");
    int a = alloc_id(); /* 1 */
    int b = alloc_id(); /* 2 */
    int c = alloc_id(); /* 3 */
    int d = alloc_id(); /* 4 */
    int e = alloc_id(); /* 5 */
    printf("allocati: %d %d %d %d %d\n", a, b, c, d, e);
    dump("dopo alloc:        ");

    printf("\n== free sparsi (nessun merge) ==\n");
    free_id(b);
    free_id(d);
    dump("dopo free 2 e 4:   ");

    printf("\n== free di un id adiacente -> MERGE (compattazione) ==\n");
    free_id(c);
    dump("dopo free 3:       ");

    printf("\n== riuso dagli intervalli (id più basso) ==\n");
    int f = alloc_id(); /* 2 */
    int g = alloc_id(); /* 3 */
    int h = alloc_id(); /* 4 */
    printf("alloc -> %d %d %d\n", f, g, h);
    dump("dopo alloc:        ");

    printf("\n== free di tutto -> si rifonde in un unico intervallo ==\n");
    free_id(a);
    free_id(e);
    free_id(f);
    free_id(g);
    free_id(h);
    dump("finale:            ");

    return 0;
}
