*=======================================================*
*	Liste d'affichage par Timer B (remplace Nickel pour la plaine : voir docs/plaine-ste.md)
*
*	Le VBL d'AGT (mode STLow200) regle le haut de l'image (adresse, decalage, palette du tampon),
*	puis appelle VBServiceVec ($a0) : _liste_vbl arme le Timer B (comptage des fins de ligne
*	affichees) sur la premiere entree de la liste active.
*	Chaque entree est un morceau de code genere par plaine.cpp. Il est declenche une ligne plus
*	tot (fin de la ligne y - 2) et attend que le compteur d'adresse video atteigne le debut de la
*	ligne y (fin de la ligne y - 1, bordure) : le retard d'une interruption (instruction longue en
*	cours, autre interruption) est absorbe et ne decale pas la suite. Puis ecritures immediates
*	(la bordure ne laisse que ~192 cycles) : registres video (adresse, HSCROLL, LINEWID), couleurs ;
*	rearmement du Timer B, vecteur $120 sur l'entree suivante, fin d'interruption, rte.
*	Mesure (Hatari, STE) : AER bit 3 = 0 (fin de la partie affichee de la ligne) ; arme sur n
*	depuis le VBL, l'interruption suit la ligne n - 1 ; avec n dans le registre de donnees, la
*	suivante tombe n fins de ligne plus loin. Entrees espacees de 2 lignes au moins, rien a la
*	ligne 1 (declenchement une ligne avant l'entree).
*
*	Liste : mot ligne de declenchement de la premiere entree (ligne de l'entree - 1, 0 = aucune),
*	mot ecart vers la deuxieme, long adresse du code de la premiere, puis le code.
*-------------------------------------------------------*

	.globl	_liste_vbl
	.globl	_liste_active
	.globl	_liste_armee
	.globl	_liste_arret
	.globl	_liste_rien

tbcr	=	$fffffa1b
tbdr	=	$fffffa21
iera	=	$fffffa07
imra	=	$fffffa13
aer	=	$fffffa03

	.text

; appelee par le VBL d'AGT (registres sauves par lui)
_liste_vbl:
	clr.b	tbcr.w				; Timer B : arret
	move.l	_liste_active,d0
	move.l	d0,_liste_armee			; (plaine.cpp ne reecrit pas une liste armee)
	beq.s	.rien
	move.l	d0,a0
	move.w	(a0),d0				; ligne de la premiere entree
	beq.s	.rien
	move.l	4(a0),$120.w
	bclr	#3,aer.w			; fins de ligne
	move.b	d0,tbdr.w
	move.b	#8,tbcr.w			; comptage d'evenements
	move.b	3(a0),tbdr.w			; ecart vers la deuxieme entree (recharge a la premiere)
	bset	#0,iera.w
	bset	#0,imra.w
.rien:	rts

; fin de chaine (vecteur de la derniere entree)
_liste_rien:
	bclr	#0,$fffffa0f.w
	rte

; arret (avant de rendre la machine)
_liste_arret:
	clr.b	tbcr.w
	bclr	#0,iera.w
	bclr	#0,imra.w
	rts

	.bss
_liste_active:	ds.l	1			; liste du tampon a montrer (ecrit par plaine.cpp)
_liste_armee:	ds.l	1			; liste en cours d'affichage (armee a la derniere VBL)
