/* compact.c
 * Elenco di id (free-list) + compattazione/deframmentazione con INDIRIZZAMENTO.
 *
 *   - alloc: rimuove un id dall'elenco (pop) e alloca nel pool dei dati
 *   - free:  riaggiunge l'id all'elenco (push), lasciando un "buco" nel pool
 *   - compact: sposta i dati vivi in testa per riempire i buchi
 *
 * Punto chiave: per compattare SENZA rompere gli id serve l'indirezione.
 * L'id è stabile; internamente punta a un indice nel pool, che può spostarsi.
 *
 * Compila:  gcc -Wall -Wextra -o compact compact.c
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX 256

static void *pool[MAX];      /* "memoria fisica": dati (con eventuali buchi) */
static int   pool_count = 0; /* slot usati nel pool (0..pool_count-1) */

typedef struct {
    int index; /* indice nel pool, o -1 se libero */
} Handle;

static Handle handles[MAX];
static int    free_ids[MAX]; /* elenco di id liberi (free-list) */
static int    free_count = 0;
static int    next_id = 1;

int mem_alloc(size_t size) {
    int id = (free_count > 0) ? free_ids[--free_count] : next_id++;
    pool[pool_count] = malloc(size);
    handles[id].index = pool_count;
    pool_count++;
    return id;
}

void *mem_get(int id) {
    if (handles[id].index < 0) {
        fprintf(stderr, "mem_get: id %d libero/inesistente\n", id);
        exit(1);
    }
    return pool[handles[id].index];
}

void mem_free(int id) {
    if (handles[id].index < 0) {
        return; /* già libero */
    }
    free(pool[handles[id].index]);
    pool[handles[id].index] = NULL; /* buco */
    handles[id].index = -1;
    free_ids[free_count++] = id;    /* riaggiunto a fine uso */
}

/* compattazione: sposta i dati vivi in testa, riempiendo i buchi.
 * Gli id NON cambiano: aggiorniamo solo handles[].index (l'indirezione). */
void mem_compact(void) {
    int write = 0;
    for (int read = 0; read < pool_count; read++) {
        if (pool[read] != NULL) {
            if (write != read) {
                pool[write] = pool[read];
                pool[read] = NULL;
                /* aggiorna l'handle che puntava a `read` -> ora `write` */
                for (int h = 1; h < next_id; h++) {
                    if (handles[h].index == read) {
                        handles[h].index = write;
                    }
                }
            }
            write++;
        }
    }
    pool_count = write;
}

/* stampa lo stato del pool (i buchi sono "-") */
void dump_pool(const char *tag) {
    printf("%s pool [", tag);
    for (int i = 0; i < pool_count; i++) {
        if (pool[i] == NULL) {
            printf(" - ");
        } else {
            printf(" %s ", (char *)pool[i]);
        }
    }
    printf("]  (pool_count=%d)\n", pool_count);
}

int main(void) {
    for (int i = 0; i < MAX; i++) {
        handles[i].index = -1;
    }

    printf("== elenco di id: alloc rimuove, free riaggiunge ==\n");

    int a = mem_alloc(16);
    strcpy((char *)mem_get(a), "A");
    int b = mem_alloc(16);
    strcpy((char *)mem_get(b), "B");
    int c = mem_alloc(16);
    strcpy((char *)mem_get(c), "C");
    int d = mem_alloc(16);
    strcpy((char *)mem_get(d), "D");
    int e = mem_alloc(16);
    strcpy((char *)mem_get(e), "E");
    printf("allocati id: a=%d b=%d c=%d d=%d e=%d\n", a, b, c, d, e);
    dump_pool("iniziale:    ");

    mem_free(b); /* buco */
    mem_free(d); /* buco */
    printf("dopo free(b) e free(d):\n");
    dump_pool("frammentato: ");

    printf("id ancora validi nonostante i buchi: a=%s c=%s e=%s\n",
           (char *)mem_get(a), (char *)mem_get(c), (char *)mem_get(e));

    mem_compact();
    printf("dopo mem_compact():\n");
    dump_pool("compattato:  ");

    printf("STESSI id, dati spostati fisicamente: a=%s c=%s e=%s\n",
           (char *)mem_get(a), (char *)mem_get(c), (char *)mem_get(e));

    int f = mem_alloc(16);
    strcpy((char *)mem_get(f), "F");
    printf("nuovo alloc: f=%d (id riciclato dalla free-list) -> %s\n",
           f, (char *)mem_get(f));
    dump_pool("finale:      ");

    mem_free(a);
    mem_free(c);
    mem_free(e);
    mem_free(f);
    return 0;
}
