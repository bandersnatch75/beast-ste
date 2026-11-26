; install.s - INSTALL.PRG : les disques du joueur -> les fichiers de donnees du jeu, sur le STE (docs/byod-ste.md ; sur PC/Mac :
; tools-py/install_ste.py). A cote du programme : les 2 IPF (DISK1.IPF, DISK2.IPF) ou une installation WHDLoad (INIT, DISK.1, DISK.2) ;
; en option PAINTING.BMP (640 x 400, 24 bits). Ecrit les fichiers a cote du jeu ; dossier de travail BEASTTMP (retire a la fin).
; Texte du TOS, 38 colonnes au plus. -DINSTALL_AUTO : sans attendre de touche (essais).

	ifnd	CI_NEED_MEM
CI_NEED_MEM	equ	3525*1024	; (memoire libre : mesure avec RESERVE, install_test.sh ; IPF : 3525 Ko passe, 3500 non)
	endif
CI_NEED_DISK	equ	24*1024*1024	; (etats utiles et sauvegardes, fichiers du jeu, images des IPF)
RC_PLACES	equ	2

	section	bss
ci_fait:	ds.w	1
ci_pas:		ds.l	1
ci_mste:	ds.w	1
ci_vitesse:	ds.w	1
	section	text
start:	move.l	4(sp),a5
	lea	stack_top,sp
	move.l	$0c(a5),d0
	add.l	$14(a5),d0
	add.l	$1c(a5),d0
	add.l	#$100,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	pea	ci_t_title
	bsr	ct_print
	pea	ci_mste_vite(pc)	; Mega STE : 16 MHz et cache le temps de l'installation (texte seulement)
	move.w	#38,-(sp)
	trap	#14
	addq.l	#6,sp
	ifd	INSTALL_AUTO
	bsr	ci_clock
	move.l	d0,ci_t0
	endif
	ifd	CI_RESERVE		; (essais : moins de memoire)
	move.l	#CI_RESERVE*1024,d0
	bsr	ct_alloc
	endif
	moveq	#-1,d0			; memoire
	bsr	ct_alloc
	ifd	INSTALL_AUTO
	move.l	d0,-(sp)		; (MESURE : memoire libre, puis duree)
	bsr	ci_hex
	move.l	(sp)+,d0
	endif
	bsr	ci_memoire
	cmp.l	#CI_NEED_MEM,d0
	bhs.s	.m
	pea	ci_t_mem
	bsr	ct_print
	bra	.key
.m:	lea	ct_n_ipf1,a0		; sources
	bsr	ct_length
	beq.s	.w
	lea	ct_n_ipf2,a0
	bsr	ct_length
	beq	.nosrc
	pea	ci_t_ipf
	bsr	ct_print
	bra.s	.pa
.w:	lea	ct_n_init,a0
	bsr	ct_length
	beq	.nosrc
	lea	ct_n_disk1,a0
	bsr	ct_length
	beq	.nosrc
	lea	ct_n_disk2,a0
	bsr	ct_length
	beq	.nosrc
	pea	ci_t_whd
	bsr	ct_print
.pa:	bsr	ci_painting
	bsr	ci_disk_free
	bhs.s	.dk
	pea	ci_t_disk
	bsr	ct_print
	bra	.key
.dk:	lea	ci_n_res,a0		; deja installe ?
	bsr	ct_length
	beq.s	.go
	pea	ci_t_again
	bsr	ct_print
	bra.s	.ask
.go:	pea	ci_t_start
	bsr	ct_print
.ask:	bsr	ci_key
	cmp.b	#27,d0
	beq	.quit
	pea	ci_dir
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp
	pea	ci_t_read
	bsr	ct_print
	bsr	ct_sources
	tst.l	d0
	bne	.err
	lea	ci_t_ntsc,a0
	tst.w	cv_pal
	beq.s	.ed
	lea	ci_t_pal,a0
.ed:	move.l	a0,-(sp)
	bsr	ct_print
	bsr	ci_convert
	tst.l	d0
	bne.s	.err
	bsr	ci_move
	tst.l	d0
	bne.s	.garde
	bsr	ci_clean
	pea	ci_t_done
	bsr	ct_print
	bra.s	.key
.err:	cmp.l	#ct_t_reread,d0		; (un fichier de travail illisible : le dossier reste, pour voir ce qu'il contient)
	bne.s	.err2
.garde:	move.l	d0,d7
	bsr	ci_ferme
	pea	ci_t_err
	bsr	ct_print
	move.l	d7,-(sp)
	bsr	ct_print
	bra.s	.key
.err2:	move.l	d0,d7
	pea	ci_t_err
	bsr	ct_print
	move.l	d7,-(sp)
	bsr	ct_print
	bsr	ci_clean
	pea	ci_t_nofile
	bsr	ct_print
	bra.s	.key
.nosrc:	pea	ci_t_nosrc
	bsr	ct_print
.key:	pea	ci_t_key
	bsr	ct_print
	bsr	ci_key
.quit:
	ifd	INSTALL_AUTO
	bsr	ci_clock		; (duree en 1/200 s, en hexadecimal ; memoire libre)
	sub.l	ci_t0,d0
	bsr	ci_hex
	clr.w	-(sp)
	pea	ci_n_quit
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	endif
	pea	ci_mste_rend(pc)
	move.w	#38,-(sp)
	trap	#14
	addq.l	#6,sp
	clr.w	-(sp)
	trap	#1

; (superviseur) cookie _MCH = $00010010 : Mega STE ; bit 0 de $ffff8e21 : 16 MHz, bit 1 : cache
ci_mste_vite:
	move.l	$5a0.w,d0
	beq.s	.r
	move.l	d0,a0
.c:	move.l	(a0),d0
	beq.s	.r
	cmp.l	#'_MCH',d0
	beq.s	.t
	addq.l	#8,a0
	bra.s	.c
.t:	cmp.l	#$00010010,4(a0)
	bne.s	.r
	move.b	$ffff8e21.w,ci_vitesse
	move.b	#3,$ffff8e21.w
	move.w	#1,ci_mste
.r:	rts
ci_mste_rend:
	tst.w	ci_mste
	beq.s	.r
	move.b	ci_vitesse,$ffff8e21.w
.r:	rts

	ifd	INSTALL_AUTO
ci_clock:
	pea	.c(pc)
	move.w	#38,-(sp)
	trap	#14
	addq.l	#6,sp
	move.l	ci_tv,d0
	rts
.c:	move.l	$4ba.w,ci_tv
	rts
ci_hex:	lea	ci_t_hex+7,a0
	moveq	#7,d1
.b:	rol.l	#4,d0
	move.w	d0,d2
	and.w	#15,d2
	move.b	.h(pc,d2.w),(a0)+
	dbra	d1,.b
	pea	ci_t_hex
	bsr	ct_print		; (retire lui-meme son argument)
	rts
.h:	dc.b	"0123456789ABCDEF"
	section	data
ci_t_hex:	dc.b	"MESURE 00000000",13,10,0
	even
	section	bss
ci_t0:	ds.l	1
ci_tv:	ds.l	1
	section	text
	endif

; d0.l = memoire libre (octets), garde : affichee en Ko (a relever sur un vrai STE, docs/tests-materiel.md)
ci_memoire:
	move.l	d0,-(sp)
	moveq	#10,d1
	lsr.l	d1,d0
	lea	ci_t_free+10+5,a0
	moveq	#4,d2
.d:	divu.w	#10,d0
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a0)
	clr.w	d0
	swap	d0
	dbra	d2,.d
	pea	ci_t_free
	bsr	ct_print
	move.l	(sp)+,d0
	rts

; -> d0.b : une touche (-DINSTALL_AUTO : aucune)
ci_key:
	ifd	INSTALL_AUTO
	moveq	#0,d0
	else
	move.w	#8,-(sp)
	trap	#1
	addq.l	#2,sp
	endif
	rts

; PAINTING.BMP verifie maintenant, pas apres la conversion : rc_bmp_ok, rc_bmp_off, rc_bmp_haut
ci_painting:
	clr.w	rc_bmp_ok
	clr.w	rc_bmp_haut
	lea	ct_n_paint,a0
	bsr	ct_length
	beq	.none
	move.l	d0,d6
	clr.w	-(sp)
	pea	ct_n_paint
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	.bad
	move.w	d0,d7
	pea	ci_bmp
	move.l	#54,-(sp)
	move.w	d7,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	lea	ci_bmp,a0
	cmp.w	#'BM',(a0)
	bne	.bad
	lea	18(a0),a1
	bsr.s	.le
	cmp.l	#640,d0
	bne	.bad
	lea	22(a0),a1
	bsr.s	.le
	tst.l	d0
	bpl.s	.h
	neg.l	d0
	move.w	#1,rc_bmp_haut
.h:	cmp.l	#400,d0
	bne	.bad
	cmp.b	#24,28(a0)
	bne	.bad
	lea	30(a0),a1
	bsr.s	.le
	tst.l	d0
	bne	.bad
	lea	10(a0),a1
	bsr.s	.le
	move.l	d0,rc_bmp_off
	add.l	#640*400*3,d0
	cmp.l	d6,d0
	bhi	.bad
	move.w	#1,rc_bmp_ok
	pea	ci_t_pbmp
	bra.s	.p
.bad:	pea	ci_t_pbad
	bra.s	.p
.none:	pea	ci_t_pdisk
.p:	bsr	ct_print
	rts
.le:	move.b	3(a1),d0
	lsl.l	#8,d0
	move.b	2(a1),d0
	lsl.l	#8,d0
	move.b	1(a1),d0
	lsl.l	#8,d0
	move.b	(a1),d0
	rts

; -> cc : place libre / CI_NEED_DISK (bhs : assez)
ci_disk_free:
	clr.w	-(sp)
	pea	ci_dfree
	move.w	#$36,-(sp)
	trap	#1
	addq.l	#8,sp
	lea	ci_dfree,a0
	move.w	10(a0),d0		; octets par secteur x secteurs par groupe
	mulu.w	14(a0),d0
	tst.w	(a0)			; (plus de 65535 groupes libres : assez)
	bne.s	.ass
	mulu.w	2(a0),d0
	cmp.l	#CI_NEED_DISK,d0
	rts
.ass:	moveq	#1,d0
	cmp.l	#0,d0			; (bhs)
	rts

; les etats utiles dans le dossier de travail (rc_plan, recette_ste.py plan_etats : debuts de recettes partages, sauvegardes
; Tnn aux embranchements), puis les recettes
ci_convert:
	move.l	#$80000,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,ci_slot
	clr.w	ci_fait
	move.l	#rc_plan,ci_pas
	moveq	#0,d7
.s:	move.l	ci_pas,a4
	move.w	6(a4),d0		; depart : une sauvegarde
	bmi.s	.sb
	move.l	ci_slot,a0
	bsr	ci_sauve_lire
	tst.l	d0
	bne	.r
	move.l	ci_pas,a4
.sb:	move.w	2(a4),cv_st_de
	move.w	4(a4),cv_st_a
	clr.w	cv_st_post
	move.l	cv_mem_game,a0
	move.l	ci_slot,a1
	move.w	(a4),d0
	bsr	cv_state_part
	tst.l	d0
	bne	.r
	move.l	ci_pas,a4
	move.w	8(a4),d1		; une sauvegarde a faire
	bmi.s	.sf
	lea	ct_n_tmp,a0
	bsr	ci_nom_t
	bsr	ci_ecrire_slot
	bne	.wr
.sf:	move.l	ci_pas,a4
	tst.w	10(a4)
	beq.s	.sn
	move.w	4(a4),cv_st_de		; l'etat fini : ce qui suit les evenements
	move.w	#1,cv_st_post
	move.l	cv_mem_game,a0
	move.l	ci_slot,a1
	move.w	(a4),d0
	bsr	cv_state_part
	tst.l	d0
	bne	.r
	move.l	ci_pas,a4
	move.w	(a4),d1
	lea	ct_n_tmp,a0
	bsr	ci_nom_s
	bsr	ci_ecrire_slot
	bne	.wr
	addq.w	#1,ci_fait
	move.w	ci_fait,d0
	lea	ci_t_st,a0
	lea	CI_ST_N(a0),a1
	bsr	ci_dec2
	move.l	a0,-(sp)
	bsr	ct_print
	bsr	ci_esc
.sn:	add.l	#12,ci_pas
	addq.w	#1,d7
	cmp.w	#RC_PLAN_N,d7
	blo	.s
	move.l	cv_mem_game,a0		; la table des fichiers gardee, la memoire du jeu rendue
	move.l	cv_table,d0
	lea	(a0,d0.l),a0
	lea	ci_table,a1
	move.w	#44*8/4-1,d0
.t:	move.l	(a0)+,(a1)+
	dbra	d0,.t
	move.l	cv_mem_game,a0
	bsr	ct_free
	lea	ci_table,a0
	sub.l	cv_table,a0
	move.l	a0,cv_mem_game
	move.l	ci_slot,a0
	bsr	ct_free
	move.l	#$80000,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,rc_pl_a
	move.l	#$80000,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,rc_pl_a+4
	move.w	#-1,rc_pl_i
	move.w	#-1,rc_pl_i+2
	bsr	rc_init
	beq	.nomem
	bsr	lz_init
	beq	.nomem
	move.l	#ci_flush,rc_flush_hook
	move.l	#ci_fin,rc_fin_hook
	move.l	#ci_etat,rc_st_hook
	clr.w	ci_ouvert
	bra	rc_run
.nomem:	lea	ct_t_nomem,a0
	move.l	a0,d0
.r:	rts
.wr:	lea	ct_t_write,a0
	move.l	a0,d0
	rts

; a0 = nom -> le contenu de la place dans ce fichier ; ne : erreur
ci_ecrire_slot:
	move.l	ci_slot,a1
	move.l	#$80000,d0
	clr.w	ct_wr_err
	bsr	ct_write
	tst.w	ct_wr_err
	rts

; d1.w -> "T.." dans ct_n_tmp
ci_nom_t:
	bsr.s	ci_nom_s
	move.b	#'T',CT_NUM_OFF(a0)
	rts

; d1.w -> "S.." dans ct_n_tmp
ci_nom_s:
	movem.l	d0-d1,-(sp)
	ext.l	d1
	divu.w	#10,d1
	add.b	#'0',d1
	move.b	d1,CT_NUM_OFF+1(a0)
	swap	d1
	add.b	#'0',d1
	move.b	d1,CT_NUM_OFF+2(a0)
	move.b	#'S',CT_NUM_OFF(a0)
	movem.l	(sp)+,d0-d1
	rts

; d0.w = sauvegarde, a0 = place : lue dans son fichier
ci_sauve_lire:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a3
	move.w	d0,d1
	lea	ct_n_tmp,a0
	bsr	ci_nom_t
	bra.s	ci_lire
; d0.w = etat, a0 = place : lu dans son fichier
ci_etat:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a3
	move.w	d0,d1
	lea	ct_n_tmp,a0
	bsr	ci_nom_s
ci_lire:
	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	ifd	CI_ESSAI_RELIRE		; (essais : relecture refusee, install_fat.sh)
	moveq	#-1,d0
	endif
	tst.l	d0
	bmi.s	.no
	move.w	d0,d6
	move.l	a3,-(sp)
	move.l	#$80000,-(sp)
	move.w	d6,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d5
	move.w	d6,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	cmp.l	#$80000,d5		; (un morceau manquant donnerait un fichier faux)
	bne.s	.no
	moveq	#0,d0
	bra.s	.f
.no:	lea	ct_t_reread,a0
	move.l	a0,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; a0 = donnees, d0.l = longueur : compresse, ou tel quel, dans <dossier>\<nom>
ci_flush:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,a3
	move.l	d0,d3
	bsr	ci_ouvrir
	tst.w	ci_lz
	beq.s	.b
	move.l	a3,a0
	move.l	d3,d0
	bsr	lz_pousse
	bra.s	.f
.b:	move.l	a3,-(sp)
	move.l	d3,-(sp)
	move.w	ci_h,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	d3,d0
	bne.s	.no
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts
.no:	lea	ct_t_write,a0
	move.l	a0,d0
	bra	rc_echec

ci_ouvrir:
	tst.w	ci_ouvert
	bne.s	.r
	move.w	#1,ci_ouvert
	move.w	rc_out_n,d0
	add.w	d0,d0
	lea	rc_lz,a0
	move.w	(a0,d0.w),ci_lz
	add.w	d0,d0
	lea	rc_noms,a0
	move.l	(a0,d0.w),a1
	lea	ct_path,a0		; <dossier>\<nom>
	lea	ct_tdir,a2
.d:	move.b	(a2)+,(a0)+
	bne.s	.d
	subq.l	#1,a0
.n:	move.b	(a1)+,(a0)+
	bne.s	.n
	lea	ct_path,a0
	tst.w	ci_lz
	beq.s	.b
	bra	lz_debut
.b:	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,ci_h
	bmi	lz_ecrit_non
.r:	rts

; d7.w = sortie finie : somme, taille, progression, Esc
ci_fin:
	bsr	ci_ouvrir		; (sortie vide)
	tst.w	ci_lz
	beq.s	.b
	bsr	lz_fin
	bra.s	.v
.b:	move.w	ci_h,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.v:	clr.w	ci_ouvert
	move.w	d7,d0
	lsl.w	#2,d0
	lea	rc_tailles,a0
	move.l	(a0,d0.w),d1
	cmp.l	rc_total,d1
	bne.s	.mauv
	lea	rc_sommes,a0
	tst.w	cv_pal
	beq.s	.som
	lea	rc_sommes_pal,a0
.som:	move.l	(a0,d0.w),d1
	cmp.l	rc_somme,d1
	beq.s	.ok
	tst.w	rc_bmp_ok		; (le tableau du joueur : pas de somme ; c'est la derniere sortie)
	beq.s	.mauv
	cmp.w	#RC_SORTIES-1,d7
	bne.s	.mauv
.ok:	move.w	d7,d0
	addq.w	#1,d0
	lea	ci_t_prog,a0
	lea	CI_PROG_N(a0),a1
	bsr	ci_dec2
	move.l	a0,-(sp)
	bsr	ct_print
	bra	ci_esc
.mauv:	lea	ci_t_bad,a0
	move.l	a0,d0
	bra	rc_echec

; les fichiers, du dossier de travail a leur place -> d0.l = 0, ou message (le dossier reste : ce qui n'a pas bouge y est)
ci_move:
	moveq	#0,d7
.p:	move.w	d7,d0
	lsl.w	#2,d0
	lea	rc_noms,a0
	move.l	(a0,d0.w),a4
	bsr	ci_chemin
	move.l	a4,-(sp)		; Fdelete (l'ancien), Frename
	move.w	#$41,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	a4,-(sp)
	pea	ct_path
	clr.w	-(sp)
	move.w	#$56,-(sp)
	trap	#1
	lea	12(sp),sp
	tst.l	d0
	bmi.s	.non
	move.l	a4,a0			; (bien arrive ?)
	bsr	ct_length
	beq.s	.non
	addq.w	#1,d7
	cmp.w	#RC_SORTIES,d7
	blo.s	.p
	moveq	#0,d0
	rts
.non:	lea	ci_t_move,a0
	move.l	a0,d0
	rts

; a4 = nom -> ct_path = <dossier>\<nom>
ci_chemin:
	lea	ct_path,a0
	lea	ct_tdir,a1
.d:	move.b	(a1)+,(a0)+
	bne.s	.d
	subq.l	#1,a0
	move.l	a4,a1
.n:	move.b	(a1)+,(a0)+
	bne.s	.n
	rts

; un fichier en cours d'ecriture : ferme
ci_ferme:
	tst.w	ci_ouvert
	beq.s	.r
	clr.w	ci_ouvert
	move.w	lz_h,d0
	tst.w	ci_lz
	bne.s	.cl
	move.w	ci_h,d0
.cl:	move.w	d0,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.r:	rts

; le dossier de travail vide et retire
ci_clean:
	bsr.s	ci_ferme
	moveq	#0,d6
.c:	move.w	d6,d1
	lea	ct_n_tmp,a0
	bsr	ci_nom_s
	bsr.s	.del
	addq.w	#1,d6
	cmp.w	#CV_ST_COUNT,d6
	blo.s	.c
	moveq	#0,d6			; (les sauvegardes)
.ct:	move.w	d6,d1
	lea	ct_n_tmp,a0
	bsr	ci_nom_t
	bsr.s	.del
	addq.w	#1,d6
	cmp.w	#RC_SAUVES,d6
	blo.s	.ct
	lea	ct_n_img1,a0
	bsr.s	.del
	lea	ct_n_img2,a0
	bsr.s	.del
	moveq	#0,d7
.p:	move.w	d7,d0
	lsl.w	#2,d0
	lea	rc_noms,a0
	move.l	(a0,d0.w),a4
	bsr	ci_chemin
	lea	ct_path,a0
	bsr.s	.del
	addq.w	#1,d7
	cmp.w	#RC_SORTIES,d7
	blo.s	.p
	pea	ci_dir
	move.w	#$3a,-(sp)
	trap	#1
	addq.l	#6,sp
	rts
.del:	move.l	a0,-(sp)
	move.w	#$41,-(sp)
	trap	#1
	addq.l	#6,sp
	rts

ci_esc:
	movem.l	d0-d2/a0-a2,-(sp)
	move.w	#$b,-(sp)
	trap	#1
	addq.l	#2,sp
	tst.w	d0
	beq.s	.n
	move.w	#8,-(sp)
	trap	#1
	addq.l	#2,sp
	cmp.b	#27,d0
	bne.s	.n
	lea	ci_t_abort,a0
	move.l	a0,d0
	bra	ci_abandon
.n:	movem.l	(sp)+,d0-d2/a0-a2
	rts
; (pendant les etats : retour de ci_convert ; pendant les recettes : de rc_run)
ci_abandon:
	tst.l	rc_flush_hook
	bne	rc_echec
	move.l	ct_sp,sp
	rts

; d0.w -> 2 chiffres en a1
ci_dec2:
	movem.l	d0-d1,-(sp)
	and.l	#$ffff,d0
	divu.w	#10,d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	swap	d0
	add.b	#'0',d0
	move.b	d0,(a1)+
	movem.l	(sp)+,d0-d1
	rts

	include	"convio.i"
	include	"recette.i"
	include	"lz68.i"
	include	"recette_data.i"

CT_NUM_OFF	equ	9
CI_PROG_N	equ	12
CI_ST_N		equ	14
	section	data
ci_t_title:	dc.b	27,"E",27,"e","SHADOW OF THE BEAST - installation",13,10,10,0
ci_t_free:	dc.b	"Memory:   00000 KB free",13,10,0
ci_t_mem:	dc.b	"Not enough free memory: 3.5 MB needed.",13,10
		dc.b	"Remove accessories and AUTO programs.",13,10,0
ci_t_ipf:	dc.b	"Disks:    DISK1.IPF, DISK2.IPF",13,10,0
ci_t_whd:	dc.b	"Disks:    WHDLoad install",13,10,0
ci_t_nosrc:	dc.b	"The game's disks are not here. Put",13,10
		dc.b	"next to INSTALL.PRG, either the two",13,10
		dc.b	"IPF images, named DISK1.IPF and",13,10
		dc.b	"DISK2.IPF, or the files of a WHDLoad",13,10
		dc.b	"install: INIT, DISK.1, DISK.2.",13,10,0
ci_t_pbmp:	dc.b	"Painting: PAINTING.BMP",13,10,0
ci_t_pdisk:	dc.b	"Painting: the one of the disks",13,10,0
ci_t_pbad:	dc.b	"PAINTING.BMP is not a BMP of 640x400,",13,10
		dc.b	"24 bits: ignored.",13,10
		dc.b	"Painting: the one of the disks",13,10,0
ci_t_disk:	dc.b	"Not enough room on this drive:",13,10
		dc.b	"24 MB needed during the installation.",13,10,0
ci_t_again:	dc.b	13,10,"The game is already installed.",13,10
		dc.b	"Any key: install again (Esc: quit)",13,10,0
ci_t_start:	dc.b	13,10,"This takes about 30 minutes on an STE.",13,10
		dc.b	"Any key: start (Esc: quit)",13,10,0
ci_t_read:	dc.b	13,10,"Reading the disks...",13,10,0
ci_t_ntsc:	dc.b	"Release: NTSC",13,10,0
ci_t_pal:	dc.b	"Release: PAL",13,10,0
ci_t_st:	dc.b	13,"Reading state 00 / ",RC_ETATS_N/10+'0',RC_ETATS_N//10+'0',0
ci_t_prog:	dc.b	13,"Converting 00 / ",RC_SORTIES/10+'0',RC_SORTIES//10+'0',0
ci_t_done:	dc.b	13,27,"K","Done. Run BEASTSTE.PRG, or BEAST2P.PRG",13,10
		dc.b	"(faster, fewer colours).",13,10
		dc.b	"You can now remove the disks' files",13,10
		dc.b	"from this folder.",13,10,0
ci_t_err:	dc.b	13,10,10,"Stopped: ",0
ci_t_nofile:	dc.b	"Nothing was installed.",13,10,0
ci_t_key:	dc.b	13,10,"Press a key.",13,10,0
ci_t_abort:	dc.b	"Esc pressed.",13,10,0
ci_t_bad:	dc.b	"these disks are not the",13,10
		dc.b	"expected ones (damaged, or another",13,10
		dc.b	"release of the game).",13,10,0
ct_t_missing:	dc.b	"a file of the disks cannot be read.",13,10,0
ct_t_nomem:	dc.b	"not enough memory.",13,10,0
ct_t_write:	dc.b	"cannot write on this drive.",13,10,0
ct_t_reread:	dc.b	"cannot read back a working",13,10
		dc.b	"file. The folder BEASTTMP stays.",13,10,0
ci_t_move:	dc.b	"cannot move a file out of the",13,10
		dc.b	"folder BEASTTMP: what is left",13,10
		dc.b	"stays in it.",13,10,0
ci_dir:		dc.b	"BEASTTMP",0
ct_tdir:	dc.b	"BEASTTMP",92,0		; (92 : une barre inverse ; vasm garde "\\" en deux octets, que seul Hatari accepte)
ct_n_tmp:	dc.b	"BEASTTMP",92,"C000.BIN",0
ct_n_img1:	dc.b	"BEASTTMP",92,"IPF1.IMG",0
ct_n_img2:	dc.b	"BEASTTMP",92,"IPF2.IMG",0
ci_n_res:	dc.b	"PLAINM8.BIN",0
ci_n_quit:	dc.b	"QUIT.FLG",0
	even

	section	bss
ci_slot:	ds.l	1
ci_h:		ds.w	1
ci_lz:		ds.w	1
ci_ouvert:	ds.w	1
	even
ci_dfree:	ds.l	4
ci_bmp:		ds.b	54
ct_path:	ds.b	64
	even
ci_table:	ds.l	88
	ds.b	4096
stack_top:
