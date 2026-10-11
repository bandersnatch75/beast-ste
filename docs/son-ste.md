# Son du STE (2026-10-11)

## Principe (repris de beast-falcon, docs/son.md)
- Le **lecteur de David Whittaker** de l'original (code 68000 : musique, sequences, echantillons)
  tourne tel quel sur le 68000 du STE. Banque de la plaine : `son_plaine.bin` (124 Ko) et ses 32
  corrections `son_plaine_patch.bin`, faites par beast-falcon (`make_assets.py son`), copiees en
  `SONPLAIN.BIN` / `SONPLAIN.COR`.
- Corrections (`son_corriger`, `src/son.s`) : acces a Paula (`$dff0xx`) -> fausse Paula en memoire
  (`son_paula`), `$bfe001` -> octet factice, DMACON -> `son_dma_*` (une voix part de l'adresse et
  de la longueur de ses registres a cet instant ; a la fin du segment, elle reprend les registres
  actuels : la boucle), attente active -> `rts`.
- **4 voix comme l'Amiga** (un bruitage prend une voix a la musique) : deux fois moins de travail
  que les 8 voix separees du Falcon.
- A chaque VBL (`son_vbl`, appele par le VBL d'AGT) : demandes (`$500` morceau, `$538` bruitage,
  `$51c` arret), tick du lecteur (`$50e`), puis **mixage par le 68000** (le travail de Paula, comme
  la version TT de beast-falcon) : les trames qui manquent jusqu'a 40 ms devant la position de
  lecture du son DMA ; voix 0 et 3 a gauche, 1 et 2 a droite ; pas 16.16 (periode de Paula) ;
  volume par table a demi-echelle (deux voix par cote : somme sans ecretage) ; la premiere voix
  d'un cote ecrit, la seconde ajoute ; tampon de mixage puis copie dans l'anneau (2048 trames).

## Mesures (SONTEST.PRG / SONTEST6.PRG, morceau 2 de la plaine)
**Bug du premier essai** (entendu par le proprietaire : "une ou deux voix au lieu de quatre") :
les voix 2 et 3 etaient muettes. Cause : **RMAC (comme MadMac) evalue les expressions de gauche a
droite, sans priorite des operateurs** : `son_voix+3*VX_TAILLE` valait `(son_voix+3)*VX_TAILLE`.
Trouve par essais voix par voix (`-DSOLO=n`), compteurs de departs, releve des registres.
Les premieres mesures (13.7 % / 23.4 %) ne mixaient donc vraiment que 2 voix.

Part du processeur (boucle de duree connue avec et sans le son, 75 VBL), 4 voix :

| frequence | processeur |
|---|---|
| 12517 Hz | **48.9 %** |
| 6258 Hz | **27.1 %** (0.54 VBL par image a 25 img/s) |
Trop cher : un mixeur plus rapide est necessaire (voir Pistes).

Fidelite (`tools-py/compare_son.py`, contre le rendu de reference de beast-falcon
`son.py musique 2 30` : lecteur dans un emulateur 68000 + Paula en Python), 6258 Hz : energie par
bande identique a 1 dB pres jusqu'a 2 kHz, pas d'aigus au-dela de 3 kHz (moitie de la frequence) ;
enveloppes correlees a 0.75 ; niveau ~2.5 fois plus bas (demi-echelle par voix).
Choix du proprietaire (a l'ecoute) : **6258 Hz** ; frequence a adapter plus tard aux modes ou aux
scenes (plaine / souterrains).

## Pistes
- **Boucle de mixage unique pour les 4 voix** (deroulee, ecriture directe dans l'anneau : gauche et
  droite a chaque trame, morceaux limites par la fin de segment la plus proche) : ~170 cycles par
  trame estimes contre ~350 aujourd'hui (passes par voix, tampon intermediaire, divisions).
- Volume 64 : sans table (14 cycles de moins par voix et par trame).
- Frequence au choix du joueur (Quality / Performance) ; bruitages seuls dans les passages charges.

## Outils
- `scripts/son.sh PROG.PRG [VBL] [sortie.wav]` : enregistrement (AVI de Hatari -> WAV).
- `tools-py/compare_son.py essai.wav reference.wav` : decalage, correlation des enveloppes,
  niveau, energie par bande.
