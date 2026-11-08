; convio.i - d'apres src/convio.i de beast-falcon : fichiers du joueur, memoire. Le programme definit : ct_t_missing, ct_t_nomem,
; ct_t_write, ct_t_reread, ct_n_img1, ct_n_img2.

; The player's files (IPF images, or a WHDLoad install), the release, the memory at the start of the game
; -> d0.l = 0, or the address of a message. cv_mem_game
ct_sources:
	move.l	sp,ct_sp
	clr.w	ct_wr_err
	lea	ct_n_ipf1,a0	; the player's files: IPF images (DISK1.IPF, DISK2.IPF), decoded into
	bsr	ct_load			;  the layout of the WHDLoad images (written as CONV\IPF1.IMG,
	beq	.whd			;  IPF2.IMG, BOOT.BIN), or a WHDLoad install
	move.l	a0,a3
	move.l	d0,d3
	move.l	#160*CV_TRACK,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,a4
	move.l	#1024,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_init
	move.l	a3,a0
	move.l	d3,d0
	move.l	a4,a1
	move.l	cv_init,a2
	bsr	cv_ipf
	move.l	d0,cv_disk1_len
	beq	.missing
	move.l	d1,d7			; bytes per track: the release
	lea	ct_n_img1,a0
	move.l	a4,a1
	move.l	cv_disk1_len,d0
	bsr	ct_write
	tst.w	ct_wr_err
	bne	.wrerr
	move.l	a3,a0
	bsr	ct_free
	move.l	a4,cv_disk1		; (in memory if there is room, ct_disks)
	lea	ct_n_ipf2,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,a3
	move.l	d0,d3
	bsr	ct_room
	bne.s	.i2
	move.l	cv_disk1,a0
	bsr	ct_free
	clr.l	cv_disk1
.i2:	move.l	#160*CV_TRACK,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,a4
	move.l	a3,a0
	move.l	d3,d0
	move.l	a4,a1
	sub.l	a2,a2
	bsr	cv_ipf
	move.l	d0,cv_disk2_len
	beq	.missing
	lea	ct_n_img2,a0
	move.l	a4,a1
	move.l	cv_disk2_len,d0
	bsr	ct_write
	tst.w	ct_wr_err
	bne	.wrerr
	move.l	a3,a0
	bsr	ct_free
	move.l	a4,cv_disk2
	tst.l	cv_disk1
	bne.s	.i3
	move.l	a4,a0
	bsr	ct_free
	clr.l	cv_disk2
.i3:
	ifd	CT_TEST
	lea	ct_n_boot,a0
	move.l	cv_init,a1
	move.l	#1024,d0
	bsr	ct_write
	endif
	lea	ct_n_img1,a0
	move.l	a0,ct_name1
	lea	ct_n_img2,a0
	move.l	a0,ct_name2
	move.w	#1,ct_ipf
	move.l	d7,d0
	bra.s	.loaded
.whd:	lea	ct_n_init,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,cv_init
	lea	ct_n_disk1,a0	; (their lengths; in memory if there is room, otherwise read on demand)
	move.l	a0,ct_name1
	bsr	ct_length
	beq	.missing
	move.l	d0,cv_disk1_len
	lea	ct_n_disk2,a0
	move.l	a0,ct_name2
	bsr	ct_length
	beq	.missing
	move.l	d0,cv_disk2_len
	bsr	ct_room
	beq.s	.whn
	lea	ct_n_disk1,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,cv_disk1
	lea	ct_n_disk2,a0
	bsr	ct_load
	beq	.missing
	move.l	a0,cv_disk2
.whn:	moveq	#0,d0			; (the release from the length of Disk.2)
.loaded:
	move.l	#ct_disk,cv_disk_hook
	move.l	d0,-(sp)
	move.l	#CT_RAW,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,ct_raw
	move.l	(sp)+,d0
	bsr	cv_edition
	tst.l	d0
	bne	.err
	move.l	#CV_TMP_SIZE,d0
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,cv_tmp
	move.l	#$80000,d0		; MEMJEU: memory of the game at its start
	bsr	ct_alloc
	beq	.nomem
	move.l	a0,a4
	move.l	#$80000/4-1,d0
.clr:	clr.l	(a0)+
	subq.l	#1,d0			; (more than 65536: not dbra)
	bpl.s	.clr
	move.l	a4,a0
	bsr	cv_mem
	tst.l	d0
	bne	.err
	move.l	a4,cv_mem_game
	moveq	#0,d0
	rts
.missing:
	lea	ct_t_missing,a0
	move.l	a0,d0
	bra.s	.err
.wrerr:	lea	ct_t_write,a0
	move.l	a0,d0
	bra.s	.err
.nomem:	lea	ct_t_nomem,a0
	move.l	a0,d0
.err:	move.l	ct_sp,sp
	rts

; d0.l = offset, d1.l = size, d2.w = disk -> a0 = these bytes (0: failed): in memory, or read (ct_raw). A working file
; (decoded IPF) that cannot be read back stops everything (ct_t_reread): the disks would then look damaged.
ct_disk:
	movem.l	d3-d4/a3,-(sp)
	move.l	d0,d3
	move.l	d1,d4
	move.l	cv_disk1,a0
	move.l	ct_name1,a3
	cmp.w	#2,d2
	bne.s	.d
	move.l	cv_disk2,a0
	move.l	ct_name2,a3
.d:	move.l	a0,d1
	beq.s	.rd
	add.l	d3,a0			; in memory
	bra	.f
.rd:	cmp.l	#CT_RAW,d4
	bhi.s	.no
	move.l	cv_disk1_len,d1		; (past the end of the disk: not a read error)
	cmp.w	#2,d2
	bne.s	.ln
	move.l	cv_disk2_len,d1
.ln:	sub.l	d4,d1
	bcs.s	.no
	cmp.l	d1,d3
	bhi.s	.no
	clr.w	-(sp)			; Fopen, Fseek, Fread, Fclose (names: not kept open, few at once)
	move.l	a3,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	ifd	CI_ESSAI_DISQUE		; (tests: read refused, install_fat.sh)
	moveq	#-1,d0
	endif
	tst.l	d0
	bmi.s	.perdu
	move.w	d0,a3
	clr.w	-(sp)
	move.w	a3,-(sp)
	move.l	d3,-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	ct_raw,-(sp)
	move.l	d4,-(sp)
	move.w	a3,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d3
	move.w	a3,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	cmp.l	d3,d4
	bne.s	.perdu
	move.l	ct_raw,a0
	bra.s	.f
.perdu:	tst.w	ct_ipf
	beq.s	.no
	lea	ct_t_reread,a0
	move.l	a0,d0
	bra	ct_fail
.no:	sub.l	a0,a0
.f:	movem.l	(sp)+,d3-d4/a3
	rts

; Z clear if the disks can stay in memory (the conversion is faster)
ct_room:
	moveq	#-1,d0
	bsr	ct_alloc
	cmp.l	#CT_DISKS_MEM,d0
	blo.s	.no
	moveq	#1,d0
	rts
.no:	moveq	#0,d0
	rts

; a0 = name -> d0.l = its length; Z set if missing
ct_length:
	movem.l	d1-d2/a0-a2,-(sp)
	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$4e,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bne.s	.no
	move.w	#$2f,-(sp)
	trap	#1
	addq.l	#2,sp
	move.l	d0,a0
	move.l	26(a0),d0
	bra.s	.f
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d1-d2/a0-a2
	tst.l	d0
	rts

; a0 = block -> Mfree (it may be 0)
ct_free:
	move.l	a0,d0
	beq.s	.f
	movem.l	d1-d2/a0-a2,-(sp)
	move.l	a0,-(sp)
	move.w	#$49,-(sp)
	trap	#1
	addq.l	#6,sp
	movem.l	(sp)+,d1-d2/a0-a2
.f:	rts

; (sp) = text: Cconws
ct_print:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	28(sp),-(sp)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	movem.l	(sp)+,d0-d2/a0-a2
	move.l	(sp)+,(sp)
	rts

; d0.l = size -> a0 = block (Malloc, any memory), Z set if none
ct_alloc:
	movem.l	d1-d2/a1-a2,-(sp)
	move.l	d0,-(sp)
	move.w	#$48,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,a0
	movem.l	(sp)+,d1-d2/a1-a2
	tst.l	d0
	rts

; a0 = name -> a0 = the file in memory, d0.l = its length; Z set if missing
ct_load:
	movem.l	d1-d7/a1-a6,-(sp)
	move.l	a0,a5
	clr.w	-(sp)			; Fsfirst(name): length
	move.l	a5,-(sp)
	move.w	#$4e,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bne.s	.no
	move.w	#$2f,-(sp)		; Fgetdta
	trap	#1
	addq.l	#2,sp
	move.l	d0,a0
	move.l	26(a0),d6		; length
	move.l	d6,d0
	bsr	ct_alloc
	beq.s	.no
	move.l	a0,a4
	clr.w	-(sp)			; Fopen, Fread, Fclose
	move.l	a5,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,d7
	move.l	a4,-(sp)
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	move.l	a4,a0
	move.l	d6,d0
	moveq	#1,d1			; (Z clear)
	bra.s	.f
.no:	moveq	#0,d1
.f:	movem.l	(sp)+,d1-d7/a1-a6
	rts

; a0 = name, a1 = data, d0.l = length: Fcreate, Fwrite, Fclose
ct_write:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	d0,d6
	move.l	a1,a4
	clr.w	-(sp)
	move.l	a0,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
	move.w	d0,d7
	move.l	a4,-(sp)
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	d6,d0
	beq.s	.c
	st	ct_wr_err
.c:	move.w	d7,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts
.f:	st	ct_wr_err
	movem.l	(sp)+,d0-d7/a0-a6
	rts


; d0.l = message: back to the caller of ct_sources, from anywhere (conversion included)
ct_fail:
	move.l	ct_sp,sp
	rts

	section	bss
CT_RAW		equ	$32000		; (what is read of a disk at once, a piece of the loader unpacked)
CT_DISKS_MEM	equ	$800000		; (free memory to keep the disks in memory)
ct_sp:		ds.l	1		; stack on entry of ct_sources
ct_wr_err:	ds.w	1		; ct_write failed
ct_ipf:		ds.w	1		; the disks are working files (decoded IPF)
	even
ct_name1:	ds.l	1		; the disks, as files
ct_name2:	ds.l	1
ct_raw:		ds.l	1		; what is read of them (CT_RAW)
	section	text
ct_n_init:	dc.b	"INIT",0
ct_n_ipf1:	dc.b	"DISK1.IPF",0
ct_n_ipf2:	dc.b	"DISK2.IPF",0
ct_n_disk1:	dc.b	"DISK.1",0
ct_n_disk2:	dc.b	"DISK.2",0
ct_n_paint:	dc.b	"PAINTING.BMP",0
	even

	include	"conv.i"

	section	text
