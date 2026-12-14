/* handle.c
 * Gestione della memoria per ID INTERI (handle) invece di puntatori grezzi.
 * In C questa volta è REALE: gli id indicizzano slot che contengono VERI
 * puntatori malloc'd. È la versione "vera" di referencing.lua / mem-man.js.
 *
 * Compila:  gcc -Wall -Wextra -o handle handle.c
 * Esegui:   ./handle
 */

#include <stdio.h>
#include <stdlib.h>

/* ---------- handle table: store a id interi ---------- */

#define MAX_SLOTS 256
#define NULL_ID (-1) /* id nullo: nessun riferimento */

typedef struct {
    void *data;   /* puntatore alla memoria allocata */
    int   in_use; /* slot occupato? */
} Slot;

static Slot slots[MAX_SLOTS];
static int  free_ids[MAX_SLOTS]; /* stack degli id riciclati (free-list) */
static int  free_count = 0;
static int  next_id = 1;         /* parte da 1 */

/* alloca `size` byte e ritorna l'id intero (handle), NON il puntatore */
int mem_alloc(size_t size) {
    int id;
    if (free_count > 0) {
        id = free_ids[--free_count]; /* riusa un id liberato */
    } else {
        id = next_id++;
        if (id >= MAX_SLOTS) {
            fprintf(stderr, "mem_alloc: slot esauriti\n");
            exit(1);
        }
    }
    slots[id].data = malloc(size);
    if (slots[id].data == NULL) {
        fprintf(stderr, "mem_alloc: malloc fallita\n");
        exit(1);
    }
    slots[id].in_use = 1;
    return id;
}

/* dereferenzia l'handle: ritorna il puntatore ai dati (con validazione) */
void *mem_get(int id) {
    if (id <= 0 || id >= MAX_SLOTS || !slots[id].in_use) {
        fprintf(stderr, "mem_get: id %d inesistente/libero\n", id);
        exit(1);
    }
    return slots[id].data;
}

/* libera lo slot e ricicla l'id nella free-list */
void mem_free(int id) {
    if (id <= 0 || id >= MAX_SLOTS || !slots[id].in_use) {
        return; /* già libero */
    }
    free(slots[id].data);
    slots[id].in_use = 0;
    free_ids[free_count++] = id;
}

/* ---------- lista concatenata su handle (come referencing.lua) ---------- */

typedef struct {
    int value;
    int next; /* id del nodo successivo, o NULL_ID */
} Node;

int list_push(int head, int value) {
    int id = mem_alloc(sizeof(Node));
    Node *n = (Node *)mem_get(id);
    n->value = value;
    n->next = head;
    return id;
}

void list_out(int head) {
    int cur = head;
    while (cur != NULL_ID) {
        Node *n = (Node *)mem_get(cur);
        printf("%d\n", n->value);
        cur = n->next;
    }
}

/* rimuove il primo nodo con value == target, trovato scorrendo la lista */
int list_remove(int head, int target) {
    int prev = NULL_ID;
    int cur = head;
    while (cur != NULL_ID) {
        Node *n = (Node *)mem_get(cur);
        if (n->value == target) {
            int next = n->next; /* salvato prima della free */
            if (prev == NULL_ID) {
                head = next; /* rimozione della testa */
            } else {
                ((Node *)mem_get(prev))->next = next; /* "scavalca" il nodo */
            }
            mem_free(cur); /* deallocazione + riciclo dell'id */
            return head;
        }
        prev = cur;
        cur = n->next;
    }
    return head; /* non trovato */
}

/* ---------- demo ---------- */

int main(void) {
    /* 1) puntatori grezzi (tradizionale): il pericolo del dangling */
    printf("== 1) puntatori grezzi: malloc/free ==\n");
    int *p = (int *)malloc(sizeof(int));
    *p = 42;
    printf("   p = %p -> %d\n", (void *)p, *p);
    free(p);
    printf("   dopo free(p), p e' DANGLING (non piu' usabile)\n\n");

    /* 2) handle table: memoria per id interi, niente puntatori esposti */
    printf("== 2) handle table: id interi ==\n");
    int a = mem_alloc(sizeof(int));
    *(int *)mem_get(a) = 10;
    int b = mem_alloc(sizeof(int));
    *(int *)mem_get(b) = 20;
    printf("   alloc a=%d (valore %d), b=%d (valore %d)\n",
           a, *(int *)mem_get(a), b, *(int *)mem_get(b));
    mem_free(a);
    printf("   free a=%d\n", a);
    int c = mem_alloc(sizeof(int));
    *(int *)mem_get(c) = 30;
    printf("   alloc c=%d riusa l'id di a; valore %d\n\n",
           c, *(int *)mem_get(c));

    /* 3) lista concatenata su handle (come referencing.lua, ma reale) */
    printf("== 3) lista concatenata su handle ==\n");
    int head = NULL_ID;
    for (int i = 5; i >= 1; i--) {
        head = list_push(head, i); /* costruisce 1 -> 2 -> 3 -> 4 -> 5 */
    }
    printf("   lista:\n");
    list_out(head);

    head = list_remove(head, 3);
    printf("   dopo rimozione di 3:\n");
    list_out(head);

    head = list_remove(head, 1); /* rimuove la testa */
    printf("   dopo rimozione di 1 (testa):\n");
    list_out(head);

    /* pulizia */
    while (head != NULL_ID) {
        Node *n = (Node *)mem_get(head);
        int nx = n->next;
        mem_free(head);
        head = nx;
    }
    mem_free(b);
    mem_free(c);

    printf("\nfine demo\n");
    return 0;
}
