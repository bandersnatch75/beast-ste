# =============================================================================
#	Shadow of the Beast -> Atari STE, avec AGT (Atari Game Tools, dml)
#	`make` : build/src/beast.prg -> emu/hd/BEASTSTE.PRG (disque C: de Hatari)
# =============================================================================

# AGT partage entre projets (depot git a part) ; compilateur local au projet
AGTROOT ?= $(HOME)/Projets/agtools
export AGTROOT
CROSS := $(CURDIR)/tools/cross-mint

PROJECT := beast

# debug/testing/release
BUILD_CFG = testing

# une seule "architecture" AGT par compilation : STE
AGLIB=$(AGLIB_STE)
AGLIB_OBJ=$(AGLIB_STE_OBJ)

USE_HATARI_NATFEATS = no
POST_UPX_PACKER = no

COMPILERDEFS += \
		-DAGT_CONFIG_WORLD_XMAJOR \

# sources du jeu autres que le programme principal (src/beast.cpp)
PROJECT_SRC_LIST = \
		src/compo_bench.s \
		src/compo.s \
		src/liste.s \
		src/objets.s \
		src/pcs.s \
		src/son.s \
		src/compo_sout.s \
		src/lzm.s \
		src/clavier.s \
		src/agt_sans_pf.s \

PROJECT_INC_LIST = \

include $(AGTROOT)/makedefs

# optimisation du C++ : -O2 (AGT : -Ofast, dont l'inlining triple presque la taille du code : 72 Ko de plus pour le jeu
# complet, qui ne tiendrait plus en 4 Mo ; vitesse presque la meme dans la plaine) ; OPT=-Ofast pour comparer ;
# souterrains : -Ofast (plus bas)
OPT ?= -O2
# en-tetes et .inl locaux : toute modification recompile les objets C++ (avant : joypad.h, commandes.h...
#  absents ; le kit du 2026-10-31 n'avait pas le correctif du joypad)
SRC_H := $(wildcard src/*.h src/*.inl) build/data/tables.h
CODEOPTFLAGS = $(TARGETFLAGS) $(OPT) -fomit-frame-pointer -fstrict-aliasing

# en-tetes generes (build/data/plaine.h)
CCINCLUDES += -Ibuild/data -Isrc

# compilateur installe dans tools/cross-mint (pas dans /opt/cross-mint)
TOOLCHAIN_INSTALL = $(CROSS)
TOOLCHAIN_PREFIX = $(CROSS)/bin/m68k-atari-mint-

# -----------------------------------------------------------------------------

HD := emu/hd
# images disquette (plus tard)
IMAGES := ./images
PY := $(HOME)/Projets/beast-falcon/tools/venv/bin/python
FALCON_DATA := $(HOME)/Projets/beast-falcon/build/data
# prototype de la plaine (docs/plaine-ste.md) et ses variantes (src/var/)
PLAINE_VAR := PLAINEI1 PLAINEI2 PLAINEI3 PLAINEI4 PLAINEI5 PLAINEI6 PLAINEI7 PLAINEI8 PLAINE2T PLAINE51 PLAINE52 PLAINE53 PLAINE54 PLAINE55 PLAINE56 PLAINE57 PLAINE58 PLAINE59 PLAINE79 PLAINEWF PLAINEWM PLAINE2F PLAINE5S PLAINE7S PLAINE5T PLAINE7T PLAINE5U PLAINE7U PLAINE71 PLAINE72 PLAINE73 PLAINE74 PLAINE2K PLAINE4K PLAINEO1 PLAINEO2 PLAINEU1 PLAINEU2 PLAINEJ0 PLAINEJX PLAINEA0 PLAINEOR PLAINEA6 PLAINEA8 PLAINE2S PLAINE2P PLAINE2Q PLAINE2C PLAINE2V PLAINE2R PLAINEZ1 PLAINEZ2 PLAINEZ3 PLAINEZ4 PLAINEMP PLAINEMS PLAINET PLAINEWD PLAINEW1 PLAINEW2 PLAINEKT PLAINEK5 \
	PLAINEMJ PLAINEP4 PLAINETZ PLAINEKH PLAINEK4 PLAINEJ4 PLAINEB1 PLAINEB2 PLAINEB3 PLAINEF1 PLAINEF2 PLAINEF3 \
	PLAINEF4 PLAINEF5 PLAINEF6 PLAINEF7 PLAINEF8 PLAINE4 PLAINEC1 PLAINEC2 PLAINEC3 PLAINE6 PLAINED1 PLAINED2 \
	PLAINED3 PLAINET0 PLAINET6 PLAINEQ0 PLAINEQ6 PLAINETF PLAINER6 PLAINER8 PLAINEG6 PLAINEG8 PLAINEFR PLAINEV8 \
	PLAINEV12 PLAINEH8 PLAINEH12 PLAINEM8 PLAINEN8 PLAINEN9 PLAINEE0 PLAINEE1 PLAINEP PLAINEP0 PLAINETG PLAINENM \
	PLAINEFM PLAINEK PLAINEKC PLAINEKS PLAINEKP PLAINEKF PLAINEKA PLAINEKB PLAINEPF PLAINEPG PLAINEKL PLAINEPL \
	PLAINEKZ PLAINEME PLAINELZ PLAINEY1 PLAINEY2 PLAINEY3 PLAINEY4 PLAINEY5 PLAINEY6 PLAINEY7 PLAINEY8 PLAINEY9 \
	PLAINEX0 PLAINEX1 PLAINEX2 PLAINEX3 PLAINEX4 PLAINEX5 PLAINEX6 PLAINEX7 PLAINEXC PLAINEXS PLAINEXN PLAINEXQ \
	PLAINEXG PLAINEXZ PLAINEOO PLAINEOP PLAINEOQ PLAINEOH PLAINEOI PLAINEOJ PLAINEOK PLAINEOL PLAINEOM PLAINEON \
	PLAINEOA PLAINEOB PLAINEOC PLAINEOD PLAINEOE PLAINEOF PLAINEOG PLAINEQW PLAINEXF PLAINEXL PLAINERA PLAINERB \
	PLAINERC PLAINERD PLAINERE PLAINERF PLAINERG PLAINERH PLAINERI
# prototype des souterrains (docs/souterrains-ste.md) et ses variantes (src/var/SOUTER*.cpp)
SOUTER_VAR := SOUTERSL SOUTERSM SOUTERSC SOUTERSU SOUTERSY SOUTERSE SOUTERSF SOUTERTE SOUTERTF SOUTERZD SOUTERZE SOUTERZG SOUTERXO SOUTERXP SOUTERXQ SOUTERXR SOUTERXM SOUTERXN SOUTERXB SOUTERXC SOUTERXD SOUTERXE SOUTERXF SOUTERXG \
	SOUTERXH SOUTERXI SOUTERXJ SOUTERXK SOUTERXL SOUTERWH SOUTERWI SOUTERWJ SOUTERWD SOUTERWE SOUTERWF SOUTERWG \
	SOUTERWA SOUTERWB SOUTERWC SOUTERDF SOUTERDN SOUTERNM SOUTERNF SOUTERXA SOUTERVA SOUTERQA SOUTERVB SOUTERQB \
	SOUTERVD SOUTERQD SOUTERV3 SOUTERQ3 SOUTERV4 SOUTERQ4 SOUTERV5 SOUTERQ5 SOUTERV6 SOUTERQ6 SOUTERV7 SOUTERQ7 \
	SOUTERV8 SOUTERQ8 SOUTERV9 SOUTERQ9 SOUTERMR SOUTERMW SOUTERMV SOUTERFJ SOUTERMJ SOUTERMI SOUTERMS SOUTERFC \
	SOUTERFP SOUTERFG SOUTERFM SOUTERLZ SOUTERLC SOUTERPZ SOUTERTA SOUTERTO SOUTERTJ SOUTERQE SOUTERPB SOUTERQC \
	SOUTERQY SOUTERQJ SOUTERQF SOUTERQP SOUTERMP SOUTERMC SOUTERJG SOUTERJC SOUTERJD SOUTERJE SOUTERJF SOUTERJA \
	SOUTERJB SOUTERCJ SOUTERCZ SOUTERCY SOUTERCR SOUTERGD SOUTERCU SOUTERCT SOUTERCH SOUTERCO SOUTERN1 SOUTERN2 \
	SOUTERN3 SOUTERF1 SOUTERF2 SOUTERF3 SOUTERF4 SOUTERF5 SOUTERB1 SOUTERB2 SOUTERB3 SOUTERB4 SOUTERB5 SOUTERB6 \
	SOUTERB7 SOUTERT SOUTERC1 SOUTERC2 SOUTERC4 SOUTERC5 SOUTERT6 SOUTERT7 SOUTERF6 SOUTERF7 SOUTERF8 SOUTERF9 \
	SOUTERFA SOUTERB8 SOUTERX SOUTERL1 SOUTERL2 SOUTERL3 SOUTERL4 SOUTERL5 SOUTERL6 SOUTERL7 SOUTERL8 SOUTERC7 \
	SOUTERC8 SOUTERC9 SOUTERB9 SOUTERCA SOUTERCB SOUTERCC SOUTERCD SOUTERLA SOUTERH1 SOUTERH2 SOUTERH3 SOUTERH4 \
	SOUTERH5 SOUTERH6 SOUTERH7 SOUTERH8 SOUTERFR SOUTERT8 SOUTERG1 SOUTERG2 SOUTERG3 SOUTERG4 SOUTERD1 SOUTERE1 \
	SOUTERJ1 SOUTERK1 SOUTERZ1 SOUTERZ2 SOUTERZ3 SOUTERZ4 SOUTERZ5 SOUTERZ6 SOUTERM1 SOUTERM2 SOUTERS0 SOUTERE2 \
	SOUTERE3 SOUTERA6 SOUTERO6 SOUTERA5 SOUTERO5 SOUTERA4 SOUTERO4 SOUTERA3 SOUTERO3 SOUTERA2 SOUTERO2 SOUTERA1 \
	SOUTERO1 SOUTERP8 SOUTERP7 SOUTERP6 SOUTERP5 SOUTERP4 SOUTERP3 SOUTERP2 SOUTERP1 SOUTERPR SOUTERQ1 SOUTERQ2 \
	SOUTERV2 SOUTERJZ SOUTERJR SOUTERJU SOUTERJV SOUTERM3 SOUTERKB SOUTERKC SOUTERKA SOUTERK9 SOUTERK8 SOUTERK7 \
	SOUTERK6 SOUTERK5 SOUTERK4 SOUTERK3 SOUTERK2 SOUTERR1 SOUTERU1 SOUTERY2 SOUTERY1 SOUTERI1 SOUTERX1 SOUTERV1 \
	SOUTERW2 SOUTERW1
BEAST_VAR := BEAST16 BEAST16N BEAST162 BEAST2P BEAST2M BEASTF8 BEASTF8J BEAST2U BEAST2J BEAST2X BEAST2T BEAST2A BEASTT2V BEASTTK BEASTL BEASTVX BEASTZM BEAST4G BEASTN4 BEASTZRI BEASTZRG BEASTZRH BEASTZRA BEASTZRB BEASTZRC BEASTZRD BEASTZRE \
	BEASTZRF BEASTPM BEASTAM BEASTCM BEASTJM BEASTFM BEASTPF BEASTPT BEASTPB BEASTPS BEASTPX BEASTMM \
	BEASTPU BEASTT BEASTTE BEASTC1 BEASTC2 BEASTC3 BEASTT2 BEASTTP BEASTT0 BEASTT2O BEASTTKO BEASTTM2 BEASTTM3 BEASTTM4 BEASTTO3 BEASTTO4 BEASTTM5 BEASTTM6 BEASTTM7 BEASTTO5 BEASTTO6 BEASTTO7 BEASTTD BEASTTDM BEASTTDK BEASTTDL BEASTTDO BEASTI BEASTWL BEASTX BEASTS0 BEASTM \
	BEASTA BEASTMJ BEASTQ BEASTW BEASTAF BEASTAJ BEASTPZ BEASTPY
# ecrans de chargement (make_ecrans.py CHARG_ECRANS)
CHARG_BIN := CHMARAIS.BIN CHPUITE.BIN CHPUITC.BIN CHPUITS.BIN CHARBRE.BIN CHARBRS.BIN CHCHATE.BIN CHCHATT.BIN CHCHATS.BIN CHJETS.BIN
INTRO_PCS := PSY.PCS REFL.PCS TITRE.PCS TABLEAU.PCS
PROGS := $(HD)/BEASTSTE.PRG $(BEAST_VAR:%=$(HD)/%.PRG) $(INTRO_PCS:%=$(HD)/%) $(HD)/TABLES.BIN $(HD)/CRANE.BIN $(HD)/TITREL.BIN $(CHARG_BIN:%=$(HD)/%) $(HD)/SONINTRO.BIN $(HD)/SONINTRO.COR $(HD)/SONFIN.BIN $(HD)/SONFIN.COR $(HD)/PCSCAL.PRG $(HD)/PCSCALM.PRG $(HD)/BENCHC.PRG $(HD)/PLAINE.PRG $(PLAINE_VAR:%=$(HD)/%.PRG) $(HD)/PLAINE.BIN $(HD)/PLAINE4.BIN $(HD)/PLAINE6.BIN $(HD)/PLAINF6.BIN $(HD)/PLAINF8.BIN $(HD)/SONTEST.PRG $(HD)/SONTEST6.PRG $(HD)/SONTESTL.PRG $(HD)/SONTESTA.PRG $(HD)/SONTESTM.PRG $(HD)/SONTESTX.PRG $(HD)/SONTESTB.PRG $(HD)/SONTESTP.PRG $(HD)/SONTESTR.PRG $(HD)/SONTESTU.PRG $(HD)/SONTESTQ.PRG $(HD)/SONTESTW.PRG $(HD)/SONTESTY.PRG $(HD)/SONTESTZ.PRG $(HD)/SONTESTC.PRG $(HD)/SONPREP.BIN $(HD)/SONPREP1.BIN $(HD)/SONPREPA.BIN $(HD)/SONPREPC.BIN $(HD)/SONPREPJ.BIN $(HD)/SONPLAIN.BIN $(HD)/SONPLAIN.COR $(HD)/PLAINV8.BIN $(HD)/PLAINV12.BIN $(HD)/PLAINM8.BIN $(HD)/PLAINQ8.BIN $(HD)/OBJETS.BIN $(HD)/OBJFIN.BIN $(HD)/FELIC.BIN \
	$(HD)/SOUTER.PRG $(SOUTER_VAR:%=$(HD)/%.PRG) $(HD)/SOUTER.BIN $(HD)/SOUTER6.BIN $(HD)/SOUTERR6.BIN $(HD)/CHATEAU.BIN $(HD)/JETPACK.BIN $(HD)/SOUTNR6.BIN $(HD)/SONPUITS.BIN $(HD)/SONPUITS.COR $(HD)/SONCHAT.BIN $(HD)/SONCHAT.COR $(HD)/SONJET.BIN $(HD)/SONJET.COR

all: $(PROGS)

.PHONY: all

$(HD)/BEASTSTE.PRG: $(BUILD_DIR)/src/beast.prg
	@mkdir -p $(HD)
	cp $< $@

# jeu complet (src/beast.cpp = plaine.cpp + src/ecrans.inl) : ecran du materiel, intro, ecran de titre, fin de partie
$(BUILD_DIR)/src/beast.o: $(SRC_H) src/plaine.cpp src/jeu.inl src/ecrans.inl build/data/plaine.h build/data/objets.h build/data/objets2p.h build/data/finale2p.h \
	build/data/ecrans.h build/data/titre.h build/data/finale.h src/finale.inl

# variantes du jeu complet (src/var/BEAST*.cpp)
$(HD)/BEAST%.PRG: $(BUILD_DIR)/src/var/BEAST%.prg
	cp $< $@
$(BEAST_VAR:%=$(BUILD_DIR)/src/var/%.o): $(SRC_H) src/plaine.cpp src/jeu.inl src/ecrans.inl build/data/plaine.h build/data/objets.h build/data/objets2p.h build/data/finale2p.h \
	build/data/ecrans.h build/data/titre.h build/data/finale.h src/finale.inl

# convertisseur des disques du joueur en 68000 (src/install, docs/byod-ste.md) : vasm de beast-falcon ; tables des etats
# (tools-py/states_table.py) : celles de beast-falcon
VASM := $(HOME)/Projets/beast-falcon/tools/bin/vasmm68k_mot
INSTALL_SRC := $(wildcard src/install/*.i src/install/*.s) $(FALCON_DATA)/states.i build/data/recette_data.i
build/data/recette_data.i: tools-py/recette_ste.py tools-py/make_objets.py tools-py/make_souter.py tools-py/make_plaine.py \
	tools-py/make_ecrans.py tools-py/make_intro.py tools-py/make_pcs.py build/data/intro.fait build/data/OBJETS.BIN build/data/OBJFIN.BIN build/data/PLAINM8.BIN build/data/SOUTERR6.BIN \
	build/data/CHATEAU.BIN build/data/JETPACK.BIN build/data/TITREL.BIN build/data/TABLES.BIN \
	tools-py/make_mur2p.py tools-py/make_titre2p.py tools-py/make_arbre2p.py build/data/MUR2P.BIN build/data/TITRE2D.BIN \
	build/data/ARBRE2P.BIN tools-py/make_pp2p.py build/data/PP2P.BIN build/data/OBJ2P.BIN build/data/OBJF2P.BIN \
	build/data/SONPREP.BIN build/data/SONPREP1.BIN build/data/SONPREPA.BIN build/data/SONPREPC.BIN build/data/SONPREPJ.BIN tools-py/make_sonprep.py
	$(PY) tools-py/recette_ste.py asm $@
build/CONVT.PRG: $(INSTALL_SRC)
	$(VASM) -m68000 -nowarn=2048 -Ftos -nosym -quiet -Isrc/install -Ibuild/data -I$(FALCON_DATA) -o $@ src/install/convt.s
build/INSTALL.PRG: $(INSTALL_SRC)
	$(VASM) -m68000 -nowarn=2048 -Ftos -nosym -quiet -Isrc/install -Ibuild/data -I$(FALCON_DATA) -o $@ src/install/install.s
build/INSTALA.PRG: $(INSTALL_SRC)
	$(VASM) -m68000 -nowarn=2048 -Ftos -nosym -quiet -DINSTALL_AUTO -Isrc/install -Ibuild/data -I$(FALCON_DATA) -o $@ src/install/install.s

# petites tables de l'original (src/tables.h)
build/data/TABLES.BIN build/data/tables.h: tools-py/make_tables.py
	$(PY) tools-py/make_tables.py build/data

# images PhotoChrome de l'intro (tools-py/make_pcs.py, affichage src/pcs.s)
build/data/intro.fait: tools-py/make_intro.py tools-py/make_pcs.py
	$(PY) tools-py/make_intro.py build/data
	touch $@
$(INTRO_PCS:%=build/data/%): build/data/intro.fait

# police, logo de l'ecran de titre, crane de la fin de partie, ecrans de chargement
build/data/ecrans.fait: tools-py/make_ecrans.py tools-py/make_intro.py
	$(PY) tools-py/make_ecrans.py build/data
	touch $@
build/data/ecrans.h build/data/titre.h build/data/CRANE.BIN build/data/FELIC.BIN build/data/TITREL.BIN $(CHARG_BIN:%=build/data/%): build/data/ecrans.fait

$(HD)/%.PCS: build/data/%.PCS tools-py/compacte.py build/lzm
	$(PY) tools-py/compacte.py brut $< $@

# musiques de l'intro et de la fin de partie (banques de beast-falcon, make_assets.py sound)
$(HD)/SONINTRO.BIN: $(FALCON_DATA)/sound_intro.bin
	cp $< $@
$(HD)/SONINTRO.COR: $(FALCON_DATA)/sound_intro_patch.bin
	cp $< $@
$(HD)/SONFIN.BIN: $(FALCON_DATA)/sound_end.bin
	cp $< $@
$(HD)/SONFIN.COR: $(FALCON_DATA)/sound_end_patch.bin
	cp $< $@

# banc de mesure des primitives de composition (docs/plaine-ste.md)
# calibration de l'affichage PhotoChrome (src/pcs.s, tools-py/pcs_calibre.py)
$(HD)/PCSCAL.PRG: $(BUILD_DIR)/src/pcscal.prg
	@mkdir -p $(HD)
	cp $< $@

$(HD)/PCSCALM.PRG: $(BUILD_DIR)/src/var/PCSCALM.prg
	cp $< $@

$(BUILD_DIR)/src/var/PCSCALM.o: $(SRC_H) src/pcscal.cpp

# test du Blitter sur vraie machine : versions du fond des souterrains (src/fvtest.cpp, retour du 2026-12-01)
$(HD)/FVTEST.PRG: $(BUILD_DIR)/src/fvtest.prg
	@mkdir -p $(HD)
	cp $< $@
# Mega STE a 8 et 16 MHz : compteur video, cache et Blitter, vitesses (src/mstest.cpp)
$(HD)/MSTEST.PRG: $(BUILD_DIR)/src/mstest.prg
	@mkdir -p $(HD)
	cp $< $@

$(HD)/BENCHC.PRG: $(BUILD_DIR)/src/benchc.prg
	@mkdir -p $(HD)
	cp $< $@

$(HD)/PLAINE.PRG: $(BUILD_DIR)/src/plaine.prg
	@mkdir -p $(HD)
	cp $< $@

$(HD)/PLAINE%.PRG: $(BUILD_DIR)/src/var/PLAINE%.prg
	@mkdir -p $(HD)
	cp $< $@

# donnees (python de beast-falcon : tools-py/make_plaine.py lit ses etats et fichiers extraits)
build/data/PLAINE.BIN build/data/plaine.h: tools-py/make_plaine.py
	$(PY) tools-py/make_plaine.py build/data

# trous figes de n pixels au plus (docs/plaine-ste.md)
build/data/PLAINE%.BIN: tools-py/make_plaine.py
	$(PY) tools-py/make_plaine.py build/data $* 0

# trous remplis (couleur du fond la plus frequente de la ligne) dans les groupes d'au plus n trous
build/data/PLAINF%.BIN: tools-py/make_plaine.py
	$(PY) tools-py/make_plaine.py build/data 0 $*

# idem, seulement dans le feuillage (bords de tronc composes ; trous isoles figes, seuil 6)
build/data/PLAINV%.BIN: tools-py/make_plaine.py
	$(PY) tools-py/make_plaine.py build/data 6 $* 1

# idem, mais au-dessus de la ligne 141 tous les trous ; feuillage seul plus bas (montagnes a trois tons : 97 jusqu'au
# 2026-11-26) ; trous remplis d'une trame des deux couleurs du fond les plus frequentes de la ligne (TRAME_TROUS)
build/data/PLAINM%.BIN: tools-py/make_plaine.py
	$(PY) tools-py/make_plaine.py build/data 6 $* 141

# donnees du jeu compressees sur le disque (tools-c/lzm.c ; versions decalees du fond retirees, recalculees au
# chargement : tools-py/compacte.py, src/fichier.h, docs/fichiers-ste.md) ; les fichiers des variantes de test restent
# tels quels (lus de la meme facon)
build/lzm: tools-c/lzm.c
	cc -O2 -o $@ $<
# herbe et mur, ecran de titre en 2 + 2 plans (defaut du jeu complet depuis le 2026-11-26 ; docs/plaine-ste.md,
# docs/ecrans-ste.md). Fichiers non compresses (petits) ; le convertisseur les compresse (install_ste.py).
all: $(HD)/MUR2P.BIN $(HD)/TITRE2D.BIN $(HD)/ARBRE2P.BIN
build/data/MUR2P.BIN: tools-py/make_mur2p.py tools-py/make_plaine.py build/data/PLAINM8.BIN
	$(PY) tools-py/make_mur2p.py build/data/PLAINM8.BIN $@
build/data/TITRE2D.BIN: tools-py/make_titre2p.py tools-py/make_mur2p.py build/data/PLAINM8.BIN build/data/TITREL.BIN
	DEVANT=1 $(PY) tools-py/make_titre2p.py build/data $@
build/data/TITRE2P.BIN: tools-py/make_titre2p.py tools-py/make_mur2p.py build/data/PLAINM8.BIN build/data/TITREL.BIN
	$(PY) tools-py/make_titre2p.py build/data $@	# (essai -DT2_DEVANT=0 : dirigeable derriere les nuages ; pas dans all)
build/data/ARBRE2P.BIN: tools-py/make_arbre2p.py tools-py/make_mur2p.py tools-py/make_ecrans.py build/data/PLAINM8.BIN
	$(PY) tools-py/make_arbre2p.py build/data $@
build/data/PP2P.BIN: tools-py/make_pp2p.py tools-py/make_mur2p.py tools-py/make_plaine.py build/data/PLAINM8.BIN
	$(PY) tools-py/make_pp2p.py build/data $@	# (premier plan en 2 + 2 : BEAST2P, PLAINE2T, PLAINEU1-2)
# objets dans la palette 2 + 2 (BEAST2P) : memes images, memes rangs (objets2p.h, finale2p.h : verifies)
build/data/OBJ2P.BIN build/data/objets2p.h: tools-py/make_objets.py tools-py/make_plaine.py build/data/PP2P.BIN
	PP2P=1 $(PY) tools-py/make_objets.py build/data
build/data/OBJF2P.BIN build/data/finale2p.h: tools-py/make_objets.py tools-py/make_plaine.py build/data/PP2P.BIN
	PP2P=1 $(PY) tools-py/make_objets.py --finale build/data
all: $(HD)/PP2P.BIN $(HD)/OBJ2P.BIN $(HD)/OBJF2P.BIN
$(HD)/MUR2P.BIN $(HD)/TITRE2D.BIN $(HD)/TITRE2P.BIN $(HD)/ARBRE2P.BIN $(HD)/PP2P.BIN: $(HD)/%.BIN: build/data/%.BIN
	cp $< $@

$(HD)/PLAINM8.BIN: build/data/PLAINM8.BIN tools-py/compacte.py build/lzm
	$(PY) tools-py/compacte.py plaine $< $@
# essai de la version 1 Mo : fond reduit a 4 versions (plaine.cpp -DFOND_V=4, variantes PLAINEY*)
$(HD)/PLAINQ8.BIN: build/data/PLAINM8.BIN tools-py/compacte.py build/lzm
	$(PY) tools-py/compacte.py plaine4 $< $@
$(HD)/SOUTERR6.BIN $(HD)/CHATEAU.BIN $(HD)/JETPACK.BIN: $(HD)/%.BIN: build/data/%.BIN tools-py/compacte.py build/lzm
	$(PY) tools-py/compacte.py souter $< $@
$(HD)/OBJETS.BIN $(HD)/OBJFIN.BIN $(HD)/OBJ2P.BIN $(HD)/OBJF2P.BIN $(HD)/TITREL.BIN: $(HD)/%.BIN: build/data/%.BIN tools-py/compacte.py build/lzm
	$(PY) tools-py/compacte.py brut $< $@

$(HD)/%.BIN: build/data/%.BIN
	cp $< $@

$(BUILD_DIR)/src/plaine.o $(PLAINE_VAR:%=$(BUILD_DIR)/src/var/%.o): $(SRC_H) src/plaine.cpp src/jeu.inl build/data/plaine.h build/data/objets.h \
	build/data/objets2p.h build/data/finale2p.h

# moteur des souterrains dans le jeu complet : src/souter.cpp sans programme principal (src/souter_mod.h), lie aux seuls
# programmes BEAST (version 1 Mo, module charge a la demande SOUTER.OVL : depot beast-ste-1m)

$(BUILD_DIR)/src/souter_mod.o: $(SRC_H) src/souter_mod.cpp src/souter.cpp src/arbre.inl src/chateau.inl src/jetpack.inl src/souter_mod.h build/data/souter.h build/data/chateau.h build/data/souter_tour.h
# (BEASTPM, BEASTAM, BEASTCM : module a joystick scripte, src/var/SOUTMODP.cpp, SOUTMODA.cpp, SOUTMODC.cpp)
BEAST_MOD := $(filter-out BEASTPM BEAST2U BEASTAM BEASTAF BEASTCM BEASTJM BEASTFM,$(BEAST_VAR))
$(BUILD_DIR)/src/beast.tos $(BEAST_MOD:%=$(BUILD_DIR)/src/var/%.tos): $(BUILD_DIR)/src/souter_mod.o
$(BUILD_DIR)/src/beast.tos $(BEAST_MOD:%=$(BUILD_DIR)/src/var/%.tos): PROJECT_OBJ += $(BUILD_DIR)/src/souter_mod.o
$(BUILD_DIR)/src/var/SOUTMODP.o $(BUILD_DIR)/src/var/SOUTMODA.o $(BUILD_DIR)/src/var/SOUTMODC.o $(BUILD_DIR)/src/var/SOUTMODJ.o $(BUILD_DIR)/src/var/SOUTMODF.o: $(SRC_H) src/souter.cpp src/arbre.inl src/chateau.inl src/jetpack.inl src/souter_mod.h build/data/souter.h build/data/chateau.h build/data/souter_tour.h
$(BUILD_DIR)/src/var/BEASTPM.tos $(BUILD_DIR)/src/var/BEAST2U.tos: $(BUILD_DIR)/src/var/SOUTMODP.o
$(BUILD_DIR)/src/var/BEASTPM.tos $(BUILD_DIR)/src/var/BEAST2U.tos: PROJECT_OBJ += $(BUILD_DIR)/src/var/SOUTMODP.o
$(BUILD_DIR)/src/var/BEASTAM.tos $(BUILD_DIR)/src/var/BEASTAF.tos: $(BUILD_DIR)/src/var/SOUTMODA.o
$(BUILD_DIR)/src/var/BEASTAM.tos $(BUILD_DIR)/src/var/BEASTAF.tos: PROJECT_OBJ += $(BUILD_DIR)/src/var/SOUTMODA.o
$(BUILD_DIR)/src/var/BEASTCM.tos: $(BUILD_DIR)/src/var/SOUTMODC.o
$(BUILD_DIR)/src/var/BEASTCM.tos: PROJECT_OBJ += $(BUILD_DIR)/src/var/SOUTMODC.o
$(BUILD_DIR)/src/var/BEASTJM.tos: $(BUILD_DIR)/src/var/SOUTMODJ.o
$(BUILD_DIR)/src/var/BEASTJM.tos: PROJECT_OBJ += $(BUILD_DIR)/src/var/SOUTMODJ.o
$(BUILD_DIR)/src/var/BEASTFM.tos: $(BUILD_DIR)/src/var/SOUTMODF.o
$(BUILD_DIR)/src/var/BEASTFM.tos: PROJECT_OBJ += $(BUILD_DIR)/src/var/SOUTMODF.o

# prototype des souterrains
$(HD)/SOUTER.PRG: $(BUILD_DIR)/src/souter.prg
	@mkdir -p $(HD)
	cp $< $@
$(HD)/SOUTER%.PRG: $(BUILD_DIR)/src/var/SOUTER%.prg
	cp $< $@
# fond colle en miroir recompose en entier, sans mode B (src/var/SOUTFC*.cpp : references de la version 1 Mo, faite
# dans le depot beast-ste-1m ; leurs jumelles SOUT1M* y sont)
SOUTFC_BASE := XO XP XQ XR XM XN XB XC XD XE XF XG XH XI XJ XK XL WH WI WJ WD WE WF WG WA WB WC C9 CA CB CD O1 O2 O3 O4 O5 O6 B9 L8 N1 N2 N3 FR V3 V4 V5 V6 V7 V8 V9 VA VB
SOUTFC_VAR := $(SOUTFC_BASE:%=SOUTFC%)
all: $(SOUTFC_VAR:%=$(HD)/%.PRG)
$(HD)/SOUTFC%.PRG: $(BUILD_DIR)/src/var/SOUTFC%.prg
	cp $< $@
$(SOUTFC_VAR:%=$(BUILD_DIR)/src/var/%.o): $(SRC_H) src/souter.cpp src/arbre.inl src/chateau.inl src/jetpack.inl build/data/souter.h \
	build/data/chateau.h build/data/souter_tour.h
build/data/SOUTER.BIN build/data/souter.h build/data/souter_tour.h: tools-py/make_souter.py tools-py/make_plaine.py
	$(PY) tools-py/make_souter.py build/data
# images non recadrees (comparaison du recadrage : SOUTERA1-A6)
# chateau (zones 5-7) : donnees pour le moteur des souterrains
build/data/CHATEAU.BIN build/data/JETPACK.BIN build/data/chateau.h build/data/chateau_zones.bin: tools-py/make_souter.py tools-py/make_plaine.py
	$(PY) tools-py/make_souter.py --chateau build/data
build/data/nr/SOUTERR6.BIN: tools-py/make_souter.py tools-py/make_plaine.py
	SOUTER_RECADRE=0 $(PY) tools-py/make_souter.py build/data/nr R6
$(HD)/SOUTNR6.BIN: build/data/nr/SOUTERR6.BIN
	cp $< $@
# trous remplis de n pixels au plus (sans le scintillement des trous figes)
build/data/SOUTERR%.BIN: tools-py/make_souter.py tools-py/make_plaine.py
	$(PY) tools-py/make_souter.py build/data R$*
# trous figes de n pixels au plus
build/data/SOUTER%.BIN: tools-py/make_souter.py tools-py/make_plaine.py
	$(PY) tools-py/make_souter.py build/data $*
# moteur des souterrains en -Ofast (2026-11-28, docs/mesures-niveaux.md : 72 -> 79 % d'images a l'heure au chateau zone 6 ;
# + 21 Ko de code pour souter_mod.o) ; la plaine reste en -O2
$(BUILD_DIR)/src/souter.o $(BUILD_DIR)/src/souter_mod.o $(SOUTER_VAR:%=$(BUILD_DIR)/src/var/%.o) $(BUILD_DIR)/src/var/SOUTMODP.o \
	$(BUILD_DIR)/src/var/SOUTMODA.o $(BUILD_DIR)/src/var/SOUTMODC.o $(BUILD_DIR)/src/var/SOUTMODJ.o \
	$(BUILD_DIR)/src/var/SOUTMODF.o: OPT := -Ofast
$(BUILD_DIR)/src/souter.o $(SOUTER_VAR:%=$(BUILD_DIR)/src/var/%.o): $(SRC_H) src/souter.cpp src/arbre.inl src/chateau.inl src/jetpack.inl build/data/souter.h build/data/chateau.h build/data/souter_tour.h

# objets (heros, ennemis, creatures...) : images pour le Blitter et tables (make_objets.py)
build/data/OBJETS.BIN build/data/objets.h: tools-py/make_objets.py tools-py/make_plaine.py
	$(PY) tools-py/make_objets.py build/data
# zone 10, la plaine finale : memes objets dans sa palette, ses ennemis, squelettes (make_objets.py --finale)
build/data/OBJFIN.BIN build/data/finale.h: tools-py/make_objets.py tools-py/make_plaine.py
	$(PY) tools-py/make_objets.py --finale build/data

# essai du son (docs/son-ste.md) ; banque son de la plaine : faite par beast-falcon (make_assets.py sound)
$(HD)/SONTEST.PRG: $(BUILD_DIR)/src/sontest.prg
	cp $< $@

$(BUILD_DIR)/src/var/SONTEST6.o $(BUILD_DIR)/src/var/SONTESTL.o $(BUILD_DIR)/src/var/SONTESTM.o $(BUILD_DIR)/src/var/SONTESTX.o \
	$(BUILD_DIR)/src/var/SONTESTB.o \
	$(BUILD_DIR)/src/var/SONTESTP.o $(BUILD_DIR)/src/var/SONTESTR.o \
	$(BUILD_DIR)/src/var/SONTESTU.o $(BUILD_DIR)/src/var/SONTESTA.o \
	$(BUILD_DIR)/src/var/SONTESTQ.o $(BUILD_DIR)/src/var/SONTESTW.o $(BUILD_DIR)/src/var/SONTESTY.o $(BUILD_DIR)/src/var/SONTESTZ.o $(BUILD_DIR)/src/var/SONTESTC.o : src/sontest.cpp

$(HD)/SONTEST%.PRG: $(BUILD_DIR)/src/var/SONTEST%.prg
	cp $< $@

$(HD)/SONPLAIN.BIN: $(FALCON_DATA)/sound_plain.bin
	cp $< $@

# mixeur prepare de la plaine (docs/son-ste.md) : morceaux 2-4 (le lecteur dans un emulateur 68000, python de beast-falcon)
build/data/SONPREP.BIN: tools-py/make_sonprep.py $(FALCON_DATA)/sound_plain.bin
	$(PY) tools-py/make_sonprep.py $(FALCON_DATA)/sound_plain.bin $@ 2 3 4
$(HD)/SONPREP.BIN: build/data/SONPREP.BIN
	cp $< $@
# idem pour l'ecran de titre : morceau 1 (charge avec les fichiers du titre, a la place de SONPREP.BIN)
build/data/SONPREP1.BIN: tools-py/make_sonprep.py $(FALCON_DATA)/sound_plain.bin
	$(PY) tools-py/make_sonprep.py $(FALCON_DATA)/sound_plain.bin $@ 1
$(HD)/SONPREP1.BIN: build/data/SONPREP1.BIN
	cp $< $@
# idem au chateau (banque SONCHAT, morceaux 1-3) et au jetpack (SONJET, morceaux 1-3), lus avec le souterrain ; arbre et
# puits (SONPUITS, morceaux 1-4 sans l'instrument $9d9a : 202 Ko a lui seul, peu de gain ; il garde le mixeur d'origine)
build/data/SONPREPC.BIN: tools-py/make_sonprep.py $(FALCON_DATA)/sound_castle.bin
	$(PY) tools-py/make_sonprep.py $(FALCON_DATA)/sound_castle.bin $@ 1 2 3
build/data/SONPREPJ.BIN: tools-py/make_sonprep.py $(FALCON_DATA)/sound_jetpack.bin
	$(PY) tools-py/make_sonprep.py $(FALCON_DATA)/sound_jetpack.bin $@ 1 2 3
build/data/SONPREPA.BIN: tools-py/make_sonprep.py $(FALCON_DATA)/sound_well.bin
	$(PY) tools-py/make_sonprep.py $(FALCON_DATA)/sound_well.bin $@ 1 2 3 4 --sauf 9d9a
$(HD)/SONPREPA.BIN: build/data/SONPREPA.BIN
	cp $< $@
$(HD)/SONPREPC.BIN: build/data/SONPREPC.BIN
	cp $< $@
$(HD)/SONPREPJ.BIN: build/data/SONPREPJ.BIN
	cp $< $@

# banque son des souterrains (beast-falcon : son_puits, morceaux 1-4)
$(HD)/SONPUITS.BIN: $(FALCON_DATA)/sound_well.bin
	cp $< $@

$(HD)/SONPUITS.COR: $(FALCON_DATA)/sound_well_patch.bin
	cp $< $@

# banque son du chateau (beast-falcon : son_chateau, fichier $38698 : morceaux 1-3)
$(HD)/SONCHAT.BIN: $(FALCON_DATA)/sound_castle.bin
	cp $< $@

$(HD)/SONCHAT.COR: $(FALCON_DATA)/sound_castle_patch.bin
	cp $< $@

# banque son du jetpack (beast-falcon : son_jetpack, fichier $386f8)
$(HD)/SONJET.BIN: $(FALCON_DATA)/sound_jetpack.bin
	cp $< $@

$(HD)/SONJET.COR: $(FALCON_DATA)/sound_jetpack_patch.bin
	cp $< $@

$(HD)/SONPLAIN.COR: $(FALCON_DATA)/sound_plain_patch.bin
	cp $< $@

# sources assembleur du projet (RMAC) ; AGT n'a de regle que pour les siennes
$(OBJ_DIR)/%.o: %.s
	@mkdir -p '$(@D)'
	$(RMAC) $(COMPILERDEFS) -I$(AGTROOT)/agtsys/m68k -o $@ $<

clean-all: clean
	rm -rf $(BUILD_DIR) $(CACHE) $(PROGS)

include $(AGTROOT)/makerules
