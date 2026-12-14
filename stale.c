/* stale.c
 * Dimostrazione minima del problema degli "id stantii" (stale id):
 * un id tenuto in memoria OLTRE la sua deallocazione, dopo il riuso
 * punta a un ALTRO oggetto -> dato sbagliato, in silenzio.
 *
 * Compila:  gcc -Wall -Wextra -o stale stale.c
 */

#include <stdio.h>

#define MAX 16

static void *slots[MAX];
static int   in_use[MAX];
static int   free_ids[MAX];
static int   free_count = 0;
static int   next_id = 1;

int alloc(void *p) {
    int id = (free_count > 0) ? free_ids[--free_count] : next_id++;
    slots[id] = p;
    in_use[id] = 1;
    return id;
}

void *get(int id) {
    return slots[id];
}

void dealloc(int id) {
    in_use[id] = 0;
    free_ids[free_count++] = id; /* id riusato in futuro */
}

int main(void) {
    char alice[] = "Alice";
    char bob[] = "Bob";

    int id = alloc(alice);                 /* id = 1 -> "Alice" */
    printf("alloc      -> id=%d, contenuto=%s\n", id, (char *)get(id));

    dealloc(id);                           /* libero l'id 1 */

    int other = alloc(bob);                /* RIUSA id=1 -> "Bob" */
    printf("riuso      -> id=%d, contenuto=%s\n", other, (char *)get(other));

    /* ... ma da qualche parte ho ancora `id` (=1), credendo sia Alice: */
    printf("STALE read -> id=%d, contenuto=%s   (credevo Alice!)\n",
           id, (char *)get(id));

    return 0;
}
