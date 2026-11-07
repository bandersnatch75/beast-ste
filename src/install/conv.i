; conv.i - d'apres src/convert.i de beast-falcon (68030), adapte au 68000 : disques du joueur -> memoire du jeu, fichiers,
; 28 etats (modele Python : tools-py/disques.py). Commentaires d'origine en anglais.
CV_LOADER_MAX	equ	$4000		; (bytes read at the start of the loader)
; convert.i - the converter ("bring your own disks", docs/sources-inventory.md, "Conversion on the
; Falcon"): the player's disks -> our data. Each piece does what a Python tool does, to the bit
; (scripts/conv_test.sh: compared with the files of the Python model). Only addresses, offsets and
; formats here, nothing of the original's content: its code that runs (the unpacker of the bootblock)
; is copied from the player's files.
;   cv_edition: the release (NTSC or PAL) from the length of its tracks.
;   cv_mem: the memory when the loader jumps to the game (memimage.py: assets/extracted/mem_jeu.bin;
;   PAL: amiga_run.pal_edition), from the disk images (Init, Disk.1, Disk.2).
;   cv_entry: a file of the table ($385b0, PAL $385a6) on a disk (amiga_run.raw_files, extract_game.py).
;   cv_ipf: an IPF image -> the disk in the layout of the WHDLoad images, and the bootblock (ipf.py).

CV_TRACK	equ	$190c		; bytes of a decoded track of the game (NTSC)
CV_TRACK_PAL	equ	6200		; (PAL)
CV_TABLE	equ	$385b0		; the file table of the game (NTSC), its 44 entries {offset, size}
CV_TABLE_PAL	equ	$385a6
CV_TABLE_END	equ	CV_TABLE+44*8
CV_UNP_START	equ	$70		; unpacker of the bootblock (ByteKiller): Init+$70 .. Init+$126,
CV_UNP_END	equ	$126		;  a0 = packed data, a1 = destination -> d0.l = 0, or -1 (checksum)
CV_BOOT		equ	$126		; Init+$126: the code unpacked at $8 by the bootblock
CV_LOADER	equ	$68000		; the loader: packed at the start of Disk.1 (first track of the game)
CV_LOADER_PAL	equ	$d4		;  (PAL: at Disk.1 + $d4)
CV_LTABLE	equ	$69200		; its table of the files {offset, size} (8 entries)
CV_TMP_SIZE	equ	$40000		; output of an unpacking before its copy

	section	text

; d0.l = bytes per track (cv_ipf), or 0: from the length of Disk.2 (WHDLoad: whole tracks) -> the
; release: cv_track, cv_pal, cv_table; d0.l = 0, or the address of an error message
cv_edition:
	movem.l	d1-d2/a0,-(sp)
	tst.l	d0
	bne.s	.len
	move.l	cv_disk2_len,d1		; WHDLoad: a whole number of tracks
	move.l	#CV_TRACK,d2
	bsr	cv_mod
	tst.l	d1
	bne.s	.pal
	move.l	#CV_TRACK,d0
	bra.s	.len
.pal:	move.l	cv_disk2_len,d1
	move.l	#CV_TRACK_PAL,d2
	bsr	cv_mod
	tst.l	d1
	bne.s	.no
	move.l	#CV_TRACK_PAL,d0
.len:	move.l	d0,cv_track
	clr.w	cv_pal
	move.l	#CV_TABLE,cv_table
	cmp.l	#CV_TRACK,d0
	beq.s	.ok
	cmp.l	#CV_TRACK_PAL,d0
	bne.s	.no
	st	cv_pal
	move.l	#CV_TABLE_PAL,cv_table
.ok:	moveq	#0,d0
	bra.s	.f
.no:	lea	cv_t_edition(pc),a0
	move.l	a0,d0
.f:	movem.l	(sp)+,d1-d2/a0
	rts

; Copies the unpacker of the player's bootblock (cv_init). Call once before cv_unpack.
cv_unpacker:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	cv_init,a0
	lea	CV_UNP_START(a0),a0
	lea	cv_unp,a1
	move.w	#CV_UNP_END-CV_UNP_START-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; a0 = packed data, a1 = destination -> d0.l = 0, or -1 (wrong checksum): the player's unpacker
cv_unpack:
	movem.l	d1-d7/a0-a6,-(sp)
	jsr	cv_unp
	movem.l	(sp)+,d1-d7/a0-a6
	rts

; d0.l = virtual offset of the game, d1.l = size, d2.w = disk (1, 2) -> a0 = the data in the disk images
; (rule of the WHDLoad slave v2.6, sotb_disk.py: disk 2 beyond $c53e8 whatever d2, offsets from $86a08
; shifted by $af54, disk 1 without its first track; PAL: the files of the loader, on disk 1 without its
; first track), or 0 out of the image
cv_virtual:
	movem.l	d0-d3,-(sp)
	move.w	d2,d3
	tst.w	cv_pal
	bne.s	.sh
	cmp.l	#$c53e8,d0
	bls.s	.dk
	moveq	#2,d3
.dk:	cmp.l	#$86a08,d0
	blo.s	.sh
	sub.l	#$af54,d0
.sh:	move.l	cv_disk2_len,d2
	cmp.w	#2,d3
	beq.s	.ok
	move.l	cv_disk1_len,d2
	sub.l	cv_track,d0
	bmi.s	.out
.ok:	add.l	d0,d1
	cmp.l	d2,d1
	bhi.s	.out
	sub.l	d0,d1			; (the size)
	move.w	d3,d2
	bsr	cv_disk_read
	bra.s	.f
.out:	sub.l	a0,a0
.f:	movem.l	(sp)+,d0-d3
	rts

; d0.l = offset, d1.l = size, d2.w = disk (1, 2) -> a0 = these bytes of its image, valid until the next call
; (0: failed): in memory (cv_disk1, cv_disk2), or read by the hook cv_disk_hook (same registers) into its buffer
cv_disk_read:
	movem.l	d0-d2/a1-a2,-(sp)
	move.l	cv_disk_hook,a0
	jsr	(a0)
	movem.l	(sp)+,d0-d2/a1-a2
	rts

; a0 = memory of the game (cv_mem), d0.l = entry of the file table (cv_table + 8 n), d1.w = disk (1, 2),
; a1 = buffer (CV_TMP_SIZE) -> d0.l = length of the file on that disk (0: no valid file there), a0 =
; its data: a ByteKiller block unpacked into a1, or a file of music as it is (starts with the player's
; movem, $48e7) in the disk image (amiga_run.raw_files, extract_game.py). PAL: the offset shifted as in
; the WHDLoad v2.4 images (amiga_run.PAL_SHIFTS: disk 1 - $c1c0 or + 0, disk 2 + 0 or - $a988, the
; first valid one)
cv_entry:
	movem.l	d1-d7/a1-a6,-(sp)
	move.l	a1,a5
	move.w	d1,d2
	move.l	4(a0,d0.l),d1		; size
	move.l	(a0,d0.l),d0		; offset
	tst.w	cv_pal
	bne.s	.pal
	bsr	cv_virtual
	move.l	a0,d3
	beq.s	.no
	bsr.s	cv_valid
	bra.s	.f
.pal:	move.l	d0,d6
	lea	cv_shifts(pc),a4
	cmp.w	#2,d2
	bne.s	.d1
	addq.l	#8,a4
.d1:	moveq	#1,d7			; two shifts
.sh:	move.l	d6,d0
	add.l	(a4)+,d0
	bmi.s	.nsh
	move.l	cv_disk1_len,d3
	cmp.w	#2,d2
	bne.s	.in
	move.l	cv_disk2_len,d3
.in:	move.l	d0,d4
	add.l	d1,d4
	cmp.l	d3,d4
	bhi.s	.nsh
	movem.l	d1-d2,-(sp)
	bsr	cv_disk_read		; (d2.w = disk)
	movem.l	(sp)+,d1-d2
	move.l	a0,d0
	beq.s	.nsh
	move.l	a5,a1
	bsr.s	cv_valid
	tst.l	d0
	bne.s	.f
.nsh:	dbra	d7,.sh
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d1-d7/a1-a6
	rts

cv_shifts:
	dc.l	-$c1c0,0,0,-$a988	; PAL, disk 1 then disk 2 (amiga_run.PAL_SHIFTS)

; a0 = data in a disk image, d1.l = size, a1 = buffer -> d0.l = length (0: not a valid file), a0 = data;
; valid: cv_raw = the data in the image (packed)
cv_valid:
	movem.l	d1-d7/a1-a6,-(sp)
	move.l	a0,cv_raw
	move.l	a1,a5
	bsr	cv_packed
	beq.s	.music
	move.l	a5,a1
	bsr	cv_unpack
	tst.l	d0
	bne.s	.music
	move.l	a5,a0
	move.l	d2,d0
	bra.s	.f
.music:	cmp.w	#$48e7,(a0)
	bne.s	.no
	move.l	d1,d0
	bra.s	.f
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d1-d7/a1-a6
	rts

; a0 = data, d1.l = size -> Z clear (bne) if it looks like a ByteKiller block whose output fits in
; the buffer (distance to its end <= size, unpacked size between that and CV_TMP_SIZE), d2.l =
; unpacked size
cv_packed:
	movem.l	d0/a1,-(sp)
	move.l	(a0),d0			; distance to the end of the packed data
	cmp.l	#16,d0
	blo.s	.no
	cmp.l	d1,d0
	bhi.s	.no
	move.l	-4(a0,d0.l),d2		; unpacked size
	cmp.l	d0,d2
	blo.s	.no
	cmp.l	#CV_TMP_SIZE,d2
	bhi.s	.no
	moveq	#1,d0			; (Z clear)
	bra.s	.f
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d0/a1
	rts

; -> a0 = the loader in the image of disk 1 (packed; its first bytes are all that is read)
cv_rd_loader:
	movem.l	d0-d2,-(sp)
	moveq	#0,d0
	tst.w	cv_pal
	beq.s	.n
	move.l	#CV_LOADER_PAL,d0
.n:	move.l	#CV_LOADER_MAX,d1
	moveq	#1,d2
	bsr	cv_disk_read
	movem.l	(sp)+,d0-d2
	rts

; a0 = 512 KB cleared -> d0.l = 0, or the address of an error message: the bootblock's code at $8, the
; loader at $68000, then its 8 files at their address, unpacked when they are ByteKiller blocks
; (memimage.py, extract_files.py)
cv_mem:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a5
	bsr	cv_unpacker
	move.l	cv_init,a0		; $8: the code of the bootblock
	lea	CV_BOOT(a0),a0
	lea	8(a5),a1
	bsr	cv_unpack
	tst.l	d0
	bne	.e_boot
	bsr	cv_rd_loader		; $68000: the loader
	lea	CV_LOADER(a5),a1
	bsr	cv_unpack
	tst.l	d0
	bne	.e_loader
	lea	CV_LTABLE(a5),a4	; its files
	lea	cv_ldest(pc),a3
	moveq	#7,d7
.file:	move.l	(a4)+,d0		; offset
	move.l	(a4)+,d1		; size
	move.l	(a3)+,d3		; destination
	moveq	#1,d2			; (disk 1, or 2 beyond $c53e8)
	bsr	cv_virtual
	move.l	a0,d4
	beq	.e_file
	bsr	cv_packed
	beq.s	.raw
	move.l	cv_tmp,a1		; unpacked into the buffer, then at its address
	bsr	cv_unpack
	tst.l	d0
	bne.s	.raw			; (not a ByteKiller block: the file as it is)
	move.l	cv_tmp,a0
	move.l	d2,d1
.raw:	lea	(a5,d3.l),a1
	subq.l	#1,d1
.cp:	move.b	(a0)+,(a1)+
	subq.l	#1,d1
	bpl.s	.cp
	dbra	d7,.file
	moveq	#0,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts
.e_boot:
	lea	cv_t_boot(pc),a0
	move.l	a0,d0
	bra.s	.f
.e_loader:
	lea	cv_t_loader(pc),a0
	move.l	a0,d0
	bra.s	.f
.e_file:
	lea	cv_t_file(pc),a0
	move.l	a0,d0
	bra.s	.f

; destinations of the 8 files of the loader's table (extract_files.py, from the loader's code): code of
; the intro with the music, pictures of the intro (twice at $6c780), the 128 KB block, the game's code
cv_ldest:
	dc.l	$500,$6c780,$763c0,$6c780,$32000,$1e986,$27620,$58f00

; The states of the original that make_assets.py reads (static_states.py, without running the game): the
; memory at the start of the game, then the loads and unpackings of the recipe (build/data/states.i,
; from tools-py/state_loads.json), the unpackings done by the game's own unpacker (sub_28960: its code
; is independent of its address, copied from the memory of the game and run here on our copy; in place,
; its output covers the end of the packed data), then the playfields of the plain (sub_325b0,
; sub_3265a: copies with absolute addresses, done here).
CV_UNPACK	equ	$28960		; the game's unpacker: a0 = packed data, a1 = destination
CV_UNPACK_END	equ	$28a16
CV_SIG		equ	43		; entry $38708: the signature of the disk (4 bytes at the virtual $190c)
CV_PF2_FILE	equ	2		; entry $385c0: playfield 2 of the plain (320x200, 3 planes)
CV_PF1_FILE	equ	1		; entry $385b8: wall and barrier (lines 179-199 of playfield 1)

; a0 = memory at the start of the game (cv_mem), a1 = 512 KB, d0.w = index of the state (states.i) ->
; a1 = the state; d0.l = 0, or the address of an error message; d1.w = 1 if a state of zone 10 (to
; finish: done, see cv_zone10)
cv_state:
	clr.w	cv_st_de		; (the whole recipe)
	move.w	#-1,cv_st_a
	move.w	#1,cv_st_post
; The same, part of the recipe: events cv_st_de to cv_st_a (-1: the end) on the memory at a1 (cv_st_de > 0:
; a1 already holds the events before it, from a saved copy, install.s), then what follows the events if cv_st_post
cv_state_part:
	movem.l	d2-d7/a0-a6,-(sp)
	move.l	a1,a5
	move.w	d0,d7
	move.l	#CV_UNPACK,d0		; the unpacker of the game, copied, caches flushed
	bsr	cv_amap
	lea	(a0,d0.l),a1
	lea	cv_unp2,a2
	move.w	#CV_UNPACK_END-CV_UNPACK-1,d0
.cu:	move.b	(a1)+,(a2)+
	dbra	d0,.cu
	move.l	a0,a6
	move.l	a6,a1			; the memory at the start of the game
	move.l	a5,a2
	move.w	cv_st_de,cv_st_skip
	bne.s	.pm
	move.l	#$80000/4-1,d0
.cm:	move.l	(a1)+,(a2)+
	subq.l	#1,d0			; (more than 65536: not dbra)
	bpl.s	.cm
.pm:	clr.l	cv_st_loaded		; entries loaded (bits)
	clr.l	cv_st_loaded+4
	lea	cv_st_list,a4
	mulu.w	#12,d7
	add.l	d7,a4
	move.l	(a4)+,a3		; events
	move.w	(a4)+,d6		; number
	move.w	(a4)+,cv_st_final
	move.l	(a4),cv_st_pass
	tst.w	cv_st_a
	bmi.s	.tout
	move.w	cv_st_a,d6
.tout:	subq.w	#1,d6
.ev:	move.w	(a3)+,d0		; kind
	move.w	(a3)+,d2		; entry
	move.l	(a3)+,d3		; destination / a0
	move.l	(a3)+,d4		; disk / a1
	tst.w	d0
	bne.s	.unp
	move.w	d2,d1			; (bit field of the 68030: bit 0 = bit 7 of the first byte)
	lsr.w	#3,d1
	lea	cv_st_loaded,a1
	move.w	d2,d0
	not.w	d0
	and.w	#7,d0
	bset	d0,(a1,d1.w)
	tst.w	cv_st_skip
	bne	.nev
	cmp.w	#CV_SIG,d2
	beq.s	.sig
	move.w	d4,d1			; the file on this disk, or the first valid one (disk 1, 2)
	bsr	cv_rawfile
	bne.s	.cp
	moveq	#1,d1
	bsr	cv_rawfile
	bne.s	.cp
	moveq	#2,d1
	bsr	cv_rawfile
	beq	.e_file
.cp:	lea	(a5,d3.l),a1		; at its address, as it is on the disk
	subq.l	#1,d0
.cpb:	move.b	(a0)+,(a1)+
	subq.l	#1,d0
	bpl.s	.cpb
	bra.s	.nev
.sig:	move.l	#$190c,d0		; disk 2: its position $190c; disk 1: the start of its first
	moveq	#4,d1			;  track of the game (the loader)
	moveq	#2,d2
	cmp.w	#2,d4
	beq.s	.sg
	moveq	#0,d0
	moveq	#1,d2
	tst.w	cv_pal
	beq.s	.sg
	move.l	#CV_LOADER_PAL,d0
.sg:	bsr	cv_disk_read
	move.l	(a0),(a5,d3.l)
	bra.s	.nev
.unp:	tst.w	cv_st_skip
	bne.s	.nev
	lea	(a5,d3.l),a0		; the game's unpacker on our copy
	lea	(a5,d4.l),a1
	movem.l	d1-d7/a0-a6,-(sp)
	jsr	cv_unp2
	movem.l	(sp)+,d1-d7/a0-a6
.nev:	tst.w	cv_st_skip
	beq.s	.n1
	subq.w	#1,cv_st_skip
.n1:	dbra	d6,.ev
	tst.w	cv_st_post
	beq	.z10
	btst	#7-CV_PF2_FILE,cv_st_loaded
	beq	.pf1
	moveq	#CV_PF2_FILE,d2		; playfield 2 (sub_325b0, $382e4 = 0: 200 lines): each line of the
	bsr	cv_unpfile		;  file (40 bytes) twice side by side at $74480 (80 bytes per line,
	beq	.e_file			;  next plane + $3e80)
	lea	$74480(a5),a1
	move.w	#3*200-1,d0
.l2:	moveq	#9,d1
.w2:	move.l	(a0),(a1)+
	move.l	(a0)+,36(a1)
	dbra	d1,.w2
	lea	40(a1),a1
	dbra	d0,.l2
.pf1:	btst	#7-CV_PF1_FILE,cv_st_loaded
	beq	.done
	moveq	#CV_PF1_FILE,d2		; wall and barrier (sub_3265a): per plane, 21 lines of the file (40
	bsr	cv_unpfile		;  bytes) twice side by side into lines 179-199 of the 3 planes of
	beq	.e_file			;  playfield 1 ($5bac0, 84 bytes per line, next plane + $41a0)
	lea	$5bac0+179*84(a5),a2
	move.l	a0,a6			; (the Blitter's source goes on from plane to plane)
	moveq	#2,d3
.p1:	move.l	a2,a1
	moveq	#20,d0
.l1:	moveq	#9,d1
.w1:	move.l	(a6),40(a1)
	move.l	(a6)+,(a1)+
	dbra	d1,.w1
	lea	84-40(a1),a1
	dbra	d0,.l1
	add.l	#$41a0,a2
	dbra	d3,.p1
.done:	tst.w	cv_pal			; PAL: the memory in the NTSC layout (Edition.ntsc)
	beq.s	.ntsc
	bsr	cv_ntsc
.ntsc:	tst.w	cv_st_final		; zone 10: the colours of its entry
	beq.s	.z10
	bsr	cv_zone10
.z10:	moveq	#0,d0
	move.w	cv_st_final,d1
.f:	movem.l	(sp)+,d2-d7/a0-a6
	rts
.e_file:
	lea	cv_t_state(pc),a0
	move.l	a0,d0
	bra.s	.f

; a5 = a state of zone 10 (NTSC layout) -> what make_assets.py takes from the segment of its entry
; ($29152-$29350): the colour words of the copperlists (static_states.zone10_colours: copies from the
; colour table of zone 10, constants, $0180 $0678 -> $0180 $0100, then the palette of the foreground
; of the last passage, cv_st_pass)
cv_zone10:
	movem.l	d0-d3/a0-a3,-(sp)
	lea	CV_Z10_TABLE(a5),a0
	lea	cv_z10_copies,a3
	moveq	#CV_Z10_COPIES-1,d3
.cp:	move.l	(a3)+,a1
	add.l	a5,a1
	move.l	(a3)+,a2
	add.l	a5,a2
	move.w	(a3)+,d0
	move.w	(a3)+,d1
	subq.w	#1,d0
.w:	move.w	(a0),(a1)
	move.w	(a0)+,(a2)
	add.w	d1,a1
	add.w	d1,a2
	dbra	d0,.w
	dbra	d3,.cp
	lea	cv_z10_const,a3
	moveq	#CV_Z10_CONST-1,d3
.k:	move.l	(a3)+,d0
	move.w	(a3)+,(a5,d0.l)
	dbra	d3,.k
	lea	$1ee66(a5),a0		; $0180 $0678 -> $0180 $0100
	lea	$1ff66(a5),a1
.r:	cmp.l	#$01800678,(a0)
	bne.s	.rn
	move.w	#$0100,2(a0)
.rn:	addq.l	#4,a0
	cmp.l	a1,a0
	blo.s	.r
	move.l	cv_st_pass,a0		; the foreground of the last passage (sub_36fcc)
	add.l	a5,a0
	lea	CV_Z10_FG1(a5),a1
	lea	CV_Z10_FG2(a5),a2
	moveq	#6,d0
.fg:	move.w	(a0),(a1)
	move.w	(a0)+,(a2)
	addq.l	#4,a1
	addq.l	#4,a2
	dbra	d0,.fg
	movem.l	(sp)+,d0-d3/a0-a3
	rts

; d0.l = NTSC address -> d0.l = its address in the release (Edition.a: the first zone of cv_pal_map that
; holds it)
cv_amap:
	tst.w	cv_pal
	beq.s	.r
	movem.l	d1/a0,-(sp)
	lea	cv_pal_map,a0
	moveq	#CV_PAL_ZONES-1,d1
.z:	cmp.l	(a0),d0
	blo.s	.n
	cmp.l	4(a0),d0
	bhs.s	.n
	add.l	8(a0),d0
	bra.s	.f
.n:	lea	12(a0),a0
	dbra	d1,.z
.f:	movem.l	(sp)+,d1/a0
.r:	rts

; a5 = a state of the PAL release -> in the NTSC layout (Edition.ntsc: each zone of cv_pal_map with a
; shift, in order, takes its bytes from the state as it was, kept in cv_tmp: the zones lie between
; CV_MAP_LO and CV_MAP_HI)
CV_MAP_LO	equ	$30000
CV_MAP_HI	equ	$39000
cv_ntsc:
	movem.l	d0-d3/a0-a3,-(sp)
	lea	CV_MAP_LO(a5),a0
	move.l	cv_tmp,a1
	move.w	#(CV_MAP_HI-CV_MAP_LO)/4-1,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	lea	cv_pal_map,a3
	moveq	#CV_PAL_ZONES-1,d3
.z:	move.l	(a3)+,d0		; start
	move.l	(a3)+,d1		; end
	move.l	(a3)+,d2		; shift
	beq.s	.n
	lea	(a5,d0.l),a1		; out[start:end] = state[start + shift:end + shift]
	move.l	cv_tmp,a0
	add.l	d0,a0
	add.l	d2,a0
	sub.l	#CV_MAP_LO,a0
	sub.l	d0,d1
	subq.l	#1,d1
.b:	move.b	(a0)+,(a1)+
	dbra	d1,.b
.n:	dbra	d3,.z
	movem.l	(sp)+,d0-d3/a0-a3
	rts

; d2.w = entry index, d1.w = disk -> d0.l = packed length (Z set: no valid file there), a0 = the file
; as it is in the disk image (cv_entry, cv_raw)
cv_rawfile:
	movem.l	d1-d7/a1-a6,-(sp)
	move.l	cv_mem_game,a0
	moveq	#0,d0
	move.w	d2,d0
	lsl.l	#3,d0
	add.l	cv_table,d0
	move.l	4(a0,d0.l),d5		; size
	move.l	cv_tmp,a1
	bsr	cv_entry
	tst.l	d0
	beq.s	.f
	move.l	cv_raw,a0
	move.l	d5,d0
.f:	movem.l	(sp)+,d1-d7/a1-a6
	rts

; d2.w = entry index -> a0 = the file unpacked (in cv_tmp; as extract_game.py writes it: disk 2, or 1),
; d0.l = its length; Z set if none
cv_unpfile:
	movem.l	d1-d7/a1-a6,-(sp)
	move.l	cv_mem_game,a0
	moveq	#0,d0
	move.w	d2,d0
	lsl.l	#3,d0
	add.l	cv_table,d0
	move.l	d0,d5
	moveq	#2,d1
	move.l	cv_tmp,a1
	bsr	cv_entry
	tst.l	d0
	bne.s	.f
	move.l	cv_mem_game,a0
	move.l	d5,d0
	moveq	#1,d1
	move.l	cv_tmp,a1
	bsr	cv_entry
	tst.l	d0
.f:	movem.l	(sp)+,d1-d7/a1-a6
	rts

	include	"states.i"

; d0.w = piece of the loader (0: the loader, 1-8: its files), a1 = buffer (CV_TMP_SIZE) -> a0 = the
; piece unpacked in a1 (or as it is in the disk image: raw files), d0.l = its length; 0: error
; (memimage.py, extract_files.py; as cv_mem reads them)
cv_lpiece:
	movem.l	d1-d7/a1-a6,-(sp)
	move.l	a1,a5
	move.w	d0,d7
	bsr	cv_rd_loader		; the loader
	bsr	cv_unpack
	tst.l	d0
	bne.s	.no
	move.l	(a0),d1			; unpacked length: the last long of its ByteKiller block
	move.l	-4(a0,d1.l),d0
	tst.w	d7
	beq.s	.f0
	lea	CV_LTABLE-CV_LOADER(a5),a4	; its file d7
	move.w	d7,d1
	subq.w	#1,d1
	lsl.w	#3,d1
	move.l	(a4,d1.w),d0		; offset
	move.l	4(a4,d1.w),d1		; size
	moveq	#1,d2
	bsr	cv_virtual
	move.l	a0,d4
	beq.s	.no
	bsr	cv_packed
	beq.s	.raw
	move.l	a5,a1
	bsr	cv_unpack
	tst.l	d0
	bne.s	.raw
	move.l	a5,a0
	move.l	d2,d0
	bra.s	.f
.raw:	move.l	d1,d0			; (as it is)
	bra.s	.f
.f0:	move.l	a5,a0
	bra.s	.f
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d1-d7/a1-a6
	rts



; d1.l mod d2.l -> d1.l
cv_mod:
.l:	cmp.l	d2,d1
	blo.s	.e
	sub.l	d2,d1
	bra.s	.l
.e:	rts

; IPF images (SPS / CAPS: ipf.py) -> the disk in the layout of the WHDLoad images. Records (type, length,
; CRC): an IMGE per track (cylinder, head, number of blocks, key of its DATA), a DATA (length of its extra
; data, ..., key; then block descriptors of 32 bytes and streams of elements: header byte = width of the
; size << 5 | type, size, bytes). A track of the game: data element (type 2) of 4 + $190c bytes (NTSC)
; or 4 + 6200 + 4 (PAL), each long word stored as its 16 odd bits then its 16 even bits, starting with
; "SOTB". Layout: head 0 of the cylinders 1-79 (disk 2: 0-79), then head 1 of the cylinders 1-79.
; The bootblock: sectors 0 and 1 of cylinder 0 head 0 (AmigaDOS data elements of 540 or 542 bytes: info,
; label, checksums, then 256 bytes of odd bits and 256 of even bits).
CV_IPF_TRACKS	equ	168		; at most (IMGE records)

; a0 = IPF file, d0.l = its length, a1 = output (at least 160 tracks of $190c bytes), a2 = 1024 bytes for
; the bootblock (or 0) -> d0.l = length of the image (0: not an IPF of Beast), d1.l = bytes per track
cv_ipf:
	movem.l	d2-d7/a0-a6,-(sp)
	move.l	a1,cv_ipf_out
	move.l	a2,cv_ipf_boot
	lea	(a0,d0.l),a6		; end of the file
	clr.l	cv_ipf_n
	clr.l	cv_ipf_len
	lea	cv_ipf_trk,a2		; tracks found: cylinder, head -> address of their 4 + N bytes, N
	move.w	#2*80*3-1,d0
.clr:	clr.l	(a2)+
	dbra	d0,.clr
	bsr	cv_ipf_head
	cmp.l	#'CAPS',(a1)
	bne	.no
.rec:	cmp.l	a6,a0			; records
	bhs	.recs
	bsr	cv_ipf_head		; (a record may be at an odd address: its header copied)
	move.l	4(a1),d2		; length of the record
	cmp.l	#'IMGE',(a1)
	bne.s	.data
	move.l	a1,a3
	move.l	cv_ipf_n,d0		; IMGE: cylinder, head, blocks, key
	cmp.l	#CV_IPF_TRACKS,d0
	bhs.s	.next
	lsl.l	#4,d0
	lea	cv_ipf_img,a1
	add.l	d0,a1
	move.l	12(a3),(a1)+		; cylinder
	move.l	16(a3),(a1)+		; head
	move.l	12+40(a3),(a1)+		; blocks
	move.l	12+52(a3),(a1)+		; key of the DATA
	addq.l	#1,cv_ipf_n
	bra.s	.next
.data:	cmp.l	#'DATA',(a1)
	bne.s	.next
	move.l	12(a1),d3		; length of the extra data
	move.l	24(a1),d4		; key
	lea	(a0,d2.l),a3		; extra data: blocks of this track
	bsr	cv_ipf_data
	add.l	d3,d2
.next:	add.l	d2,a0
	bra.s	.rec
.recs:	moveq	#1,d5			; disk 1 (no track of the game at cylinder 0 head 0) or 2
	lea	cv_ipf_trk,a2
	tst.l	(a2)
	beq.s	.d1
	moveq	#0,d5
.d1:	move.l	cv_ipf_len,d1		; bytes per track
	beq	.no
	move.l	cv_ipf_out,a1
	moveq	#0,d6			; head
.head:	move.l	d5,d7			; cylinder
	tst.w	d6
	beq.s	.cyl
	moveq	#1,d7
.cyl:	move.l	d7,d0
	add.w	d0,d0
	add.w	d6,d0
	mulu.w	#12,d0
	lea	cv_ipf_trk,a2
	move.l	(a2,d0.l),d0		; address of the track (0: missing: zeros, as ipf.py)
	beq.s	.zero
	move.l	d0,a0
	addq.l	#4,a0			; (after "SOTB": decoded in place already, see cv_ipf_data)
	move.l	d1,d0
	subq.l	#1,d0
.cp:	move.b	(a0)+,(a1)+
	subq.l	#1,d0
	bpl.s	.cp
	bra.s	.tn
.zero:	move.l	d1,d0
	subq.l	#1,d0
.z:	clr.b	(a1)+
	subq.l	#1,d0
	bpl.s	.z
.tn:	addq.w	#1,d7
	cmp.w	#80,d7
	blo.s	.cyl
	addq.w	#1,d6
	cmp.w	#2,d6
	blo.s	.head
	move.l	a1,d0
	sub.l	cv_ipf_out,d0
	bra.s	.f
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d2-d7/a0-a6
	rts

; a3 = extra data of a DATA record, d4.l = its key: the IMGE of that key, its blocks; a data element of
; a track of the game decoded in place (long words: odd / even bits put back) and noted in
; cv_ipf_trk; the sectors 0 and 1 of cylinder 0 head 0 into the bootblock
cv_ipf_data:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	cv_ipf_img,a1		; the IMGE of the key
	move.l	cv_ipf_n,d0
	subq.l	#1,d0
	bmi	.f
.k:	cmp.l	12(a1),d4
	beq.s	.img
	lea	16(a1),a1
	dbra	d0,.k
	bra	.f
.img:	move.l	(a1),d6			; cylinder
	move.l	4(a1),d7		; head
	move.l	8(a1),d5		; blocks
	subq.l	#1,d5
	bmi	.f
	move.l	a3,a4			; block descriptors
.blk:	lea	cv_ipf_r,a1		; (odd addresses: the descriptor copied)
	moveq	#31,d0
	move.l	a4,a0
.dc:	move.b	(a0)+,(a1)+
	dbra	d0,.dc
	lea	cv_ipf_r,a1
	move.l	28(a1),d0		; offset of its stream
	lea	(a3,d0.l),a5
	move.l	20(a1),d3		; flags (bit 2: sizes in bits)
.el:	moveq	#0,d0
	move.b	(a5)+,d0		; header: width << 5 | type
	beq.s	.nblk
	move.w	d0,d1
	lsr.w	#5,d1			; width of the size
	and.w	#31,d0			; type
	moveq	#0,d2
	subq.w	#1,d1
	bmi.s	.sz
.w:	lsl.l	#8,d2
	move.b	(a5)+,d2
	dbra	d1,.w
.sz:	btst	#2,d3
	beq.s	.by
	addq.l	#7,d2
	lsr.l	#3,d2
.by:	cmp.w	#2,d0			; data element
	bne.s	.skip
	move.l	a5,a0
	move.l	d2,d1
	bsr	cv_ipf_elem
.skip:	add.l	d2,a5
	bra.s	.el
.nblk:	lea	32(a4),a4
	dbra	d5,.blk
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; a0 = record -> a1 = its first 96 bytes, at an even address (a0 kept)
cv_ipf_head:
	movem.l	d0/a0,-(sp)
	lea	cv_ipf_r,a1
	moveq	#95,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	lea	cv_ipf_r,a1
	movem.l	(sp)+,d0/a0
	rts

; a0 = element at an odd address, d1.l = its length -> a0 = one byte lower, the element moved there (it covers the last
; byte of its header, already read)
cv_ipf_pair:
	movem.l	d0/a1,-(sp)
	move.l	a0,a1
	subq.l	#1,a0
	move.l	a0,-(sp)
	move.l	d1,d0
	subq.l	#1,d0
.c:	move.b	(a1)+,(a0)+
	subq.l	#1,d0
	bpl.s	.c
	move.l	(sp)+,a0
	movem.l	(sp)+,d0/a1
	rts

; a0 = data element, d1.l = its length, d6 = cylinder, d7 = head (cv_ipf_data)
cv_ipf_elem:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#CV_TRACK,d2		; NTSC: 4 + $190c
	cmp.l	#4+CV_TRACK,d1
	beq	.game
	move.l	#6200,d2		; PAL: 4 + 6200 + 4
	cmp.l	#4+6200+4,d1
	beq.s	.game
	tst.l	cv_ipf_boot		; bootblock: AmigaDOS sector of cylinder 0 head 0
	beq	.f
	tst.l	d6
	bne	.f
	tst.l	d7
	bne	.f
	cmp.l	#540,d1
	beq.s	.sec
	cmp.l	#542,d1
	bne	.f
.sec:	move.w	a0,d0
	btst	#0,d0
	beq.s	.se
	bsr	cv_ipf_pair
.se:	move.l	a0,a1			; info: format, track, sector, sectors left
	bsr	cv_unsplit
	lsr.l	#8,d0
	and.l	#$ff,d0			; sector
	cmp.w	#2,d0
	bhs	.f
	move.l	cv_ipf_boot,a2
	lsl.w	#8,d0
	add.w	d0,d0
	add.l	d0,a2			; + 512 * sector
	lea	28(a0),a3		; 256 bytes of odd bits, 256 of even bits
	move.w	#255,d5
.sb:	move.b	(a3),d1
	move.b	256(a3),d2
	addq.l	#1,a3
	moveq	#7,d4
	moveq	#0,d0
.sbit:	add.b	d1,d1
	roxl.w	#1,d0
	add.b	d2,d2
	roxl.w	#1,d0
	dbra	d4,.sbit
	move.w	d0,(a2)+
	dbra	d5,.sb
	bra.s	.f
.game:	move.w	a0,d0
	btst	#0,d0
	beq.s	.ge
	bsr	cv_ipf_pair
.ge:	move.l	a0,a1			; decoded in place, long by long
	move.l	d1,d4
	lsr.l	#2,d4
	subq.l	#1,d4
	move.l	a0,a2
.dl:	bsr	cv_unsplit
	addq.l	#4,a1
	move.l	d0,(a2)+
	subq.l	#1,d4
	bpl.s	.dl
	cmp.l	#'SOTB',(a0)
	bne.s	.f
	cmp.l	#80,d6			; (cylinders beyond 79: not in the images)
	bhs.s	.f
	move.l	d2,cv_ipf_len
	move.l	d6,d0			; noted: cylinder, head -> address
	add.w	d0,d0
	add.w	d7,d0
	mulu.w	#12,d0
	lea	cv_ipf_trk,a2
	move.l	a0,(a2,d0.l)
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; a1 = 4 bytes: 16 odd bits then 16 even bits of a long word -> d0.l = the long word
cv_unsplit:
	movem.l	d1-d3,-(sp)
	move.w	(a1),d1
	move.w	2(a1),d2
	moveq	#15,d3
	moveq	#0,d0
.b:	add.w	d1,d1
	roxl.l	#1,d0
	add.w	d2,d2
	roxl.l	#1,d0
	dbra	d3,.b
	movem.l	(sp)+,d1-d3
	rts

cv_t_boot:	dc.b	"the bootblock does not unpack: not the expected disks",13,10,0
cv_t_loader:	dc.b	"the loader does not unpack: not the expected disks",13,10,0
cv_t_file:	dc.b	"a file is outside the disks: not the expected ones",13,10,0
cv_t_state:	dc.b	"a file is on neither disk: not the expected disks",13,10,0
cv_t_edition:	dc.b	"tracks of an unknown length: neither NTSC nor PAL",13,10,0
	even

	section	bss
cv_init:	ds.l	1		; Init (1024 bytes: the bootblock)
cv_disk1:	ds.l	1		; Disk.1, Disk.2 (images of the WHDLoad install) and their lengths
cv_disk1_len:	ds.l	1
cv_disk2:	ds.l	1
cv_disk2_len:	ds.l	1
cv_tmp:		ds.l	1		; CV_TMP_SIZE bytes
cv_track:	ds.l	1		; the release (cv_edition): bytes per track, PAL (-1) or NTSC (0),
cv_table:	ds.l	1		;  address of its file table
cv_pal:		ds.w	1
	even
cv_raw:		ds.l	1		; cv_entry: the file accepted, as it is in the disk image
cv_mem_game:	ds.l	1		; the memory at the start of the game (for cv_state: its file table)
cv_st_loaded:	ds.l	2		; cv_state: entries loaded by the recipe (bits), zone 10
cv_st_final:	ds.w	1
cv_st_de:	ds.w	1		; cv_state_part
cv_st_a:	ds.w	1
cv_st_post:	ds.w	1
cv_st_skip:	ds.w	1
	even
cv_st_pass:	ds.l	1		; zone 10: palette of the last passage
cv_disk_hook:	ds.l	1		; hook: reads a disk (cv_disk_read)
cv_unp2:	ds.b	CV_UNPACK_END-CV_UNPACK	; the unpacker of the game, copied
	even
cv_unp:		ds.b	CV_UNP_END-CV_UNP_START	; the unpacker of the bootblock, copied
	even
cv_ipf_out:	ds.l	1		; cv_ipf: output, bootblock, number of IMGE, bytes per track
cv_ipf_boot:	ds.l	1
cv_ipf_n:	ds.l	1
cv_ipf_len:	ds.l	1
cv_ipf_img:	ds.l	4*CV_IPF_TRACKS	; cylinder, head, blocks, key
cv_ipf_trk:	ds.l	3*2*80		; per cylinder and head: the track (its decoded data element)
cv_ipf_r:	ds.b	96		; a record or a descriptor at an even address
	section	text
