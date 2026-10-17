// jeu complet 1 Mo, mesure : zone 10 de son debut au boss, en combat, invincible : histogramme de la duree des images (console) ; sans preparation du fond ancre a l approche (ANC_TRANCHE 0)
#define INTRO 0
#define SANS_TITRE
#define DEPART_FINALE
#define AUTOTEST 3
#define INVINCIBLE
#define BENCH_TOUR 1
#define BENCH_FIN (2 * 0xcdc - 8)
#define ECRANS 1
#define SANS_ARBRES 3
#define ANCRES { { -32000, 3203, 3203 }, { 13632, 32767, 13632 } }
#define PLAINE_1M
#define ANC_TRANCHE 0
#include "../plaine.cpp"
