# =============================================================================
#	Shadow of the Beast -> Atari STE, avec AGT (Atari Game Tools, dml)
#	`make` : build/src/beast.prg -> emu/hd/BEAST.PRG (disque C: de Hatari)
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
		src/son.s \

PROJECT_INC_LIST = \

include $(AGTROOT)/makedefs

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
# prototype de la plaine (docs/plaine-ste.md) et ses variantes (src/var/)
PLAINE_VAR := PLAINET PLAINEW1 PLAINEW2 PLAINEKT PLAINEK5 PLAINEMJ PLAINEP4 PLAINETZ PLAINEKH PLAINEK4 PLAINEJ4 PLAINEB1 PLAINEB2 PLAINEB3 PLAINEF1 PLAINEF2 PLAINEF3 PLAINEF4 PLAINEF5 PLAINEF6 PLAINEF7 PLAINEF8 \
	PLAINE4 PLAINEC1 PLAINEC2 PLAINEC3 PLAINE6 PLAINED1 PLAINED2 PLAINED3 PLAINET0 PLAINET6 PLAINEQ0 PLAINEQ6 PLAINETF PLAINER6 PLAINER8 PLAINEG6 PLAINEG8 PLAINEFR PLAINEV8 PLAINEV12 PLAINEH8 PLAINEH12 PLAINEM8 PLAINEN8 PLAINEN9 PLAINEE0 PLAINEE1 PLAINEP PLAINEP0 PLAINETG PLAINENM PLAINEFM PLAINEK PLAINEKC PLAINEKS PLAINEKP PLAINEKF PLAINEKA PLAINEKB PLAINEPF PLAINEPG PLAINEKL PLAINEPL PLAINEKZ PLAINEME
PROGS := $(HD)/BEAST.PRG $(HD)/BENCHC.PRG $(HD)/PLAINE.PRG $(PLAINE_VAR:%=$(HD)/%.PRG) $(HD)/PLAINE.BIN $(HD)/PLAINE4.BIN $(HD)/PLAINE6.BIN $(HD)/PLAINF6.BIN $(HD)/PLAINF8.BIN $(HD)/SONTEST.PRG $(HD)/SONTEST6.PRG $(HD)/SONTESTL.PRG $(HD)/SONTESTM.PRG $(HD)/SONTESTX.PRG $(HD)/SONPLAIN.BIN $(HD)/SONPLAIN.COR $(HD)/PLAINV8.BIN $(HD)/PLAINV12.BIN $(HD)/PLAINM8.BIN $(HD)/OBJETS.BIN

all: $(PROGS)
.PHONY: all

$(HD)/BEAST.PRG: $(BUILD_DIR)/src/beast.prg
	@mkdir -p $(HD)
	cp $< $@

# banc de mesure des primitives de composition (docs/plaine-ste.md)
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

# idem, mais dans le ciel (lignes 0-96) tous les trous ; feuillage seul devant les montagnes
build/data/PLAINM%.BIN: tools-py/make_plaine.py
	$(PY) tools-py/make_plaine.py build/data 6 $* 97

$(HD)/%.BIN: build/data/%.BIN
	cp $< $@

$(BUILD_DIR)/src/plaine.o $(PLAINE_VAR:%=$(BUILD_DIR)/src/var/%.o): src/plaine.cpp src/jeu.inl build/data/plaine.h build/data/objets.h

# objets (heros, ennemis, creatures...) : images pour le Blitter et tables (make_objets.py)
build/data/OBJETS.BIN build/data/objets.h: tools-py/make_objets.py tools-py/make_plaine.py
	$(PY) tools-py/make_objets.py build/data

# essai du son (docs/son-ste.md) ; banque son de la plaine : faite par beast-falcon (make_assets.py son)
FALCON_DATA := $(HOME)/Projets/beast-falcon/build/data
$(HD)/SONTEST.PRG: $(BUILD_DIR)/src/sontest.prg
	cp $< $@

$(BUILD_DIR)/src/var/SONTEST6.o $(BUILD_DIR)/src/var/SONTESTL.o $(BUILD_DIR)/src/var/SONTESTM.o $(BUILD_DIR)/src/var/SONTESTX.o: src/sontest.cpp

$(HD)/SONTEST%.PRG: $(BUILD_DIR)/src/var/SONTEST%.prg
	cp $< $@

$(HD)/SONPLAIN.BIN: $(FALCON_DATA)/son_plaine.bin
	cp $< $@

$(HD)/SONPLAIN.COR: $(FALCON_DATA)/son_plaine_patch.bin
	cp $< $@

# sources assembleur du projet (RMAC) ; AGT n'a de regle que pour les siennes
$(OBJ_DIR)/%.o: %.s
	@mkdir -p '$(@D)'
	$(RMAC) $(COMPILERDEFS) -o $@ $<

clean-all: clean
	rm -rf $(BUILD_DIR) $(CACHE) $(PROGS)

include $(AGTROOT)/makerules
