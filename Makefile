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

PROJECT_INC_LIST = \

include $(AGTROOT)/makedefs

# compilateur installe dans tools/cross-mint (pas dans /opt/cross-mint)
TOOLCHAIN_INSTALL = $(CROSS)
TOOLCHAIN_PREFIX = $(CROSS)/bin/m68k-atari-mint-

# -----------------------------------------------------------------------------

HD := emu/hd
# images disquette (plus tard)
IMAGES := ./images
PROGS := $(HD)/BEAST.PRG

all: $(PROGS)
.PHONY: all

$(HD)/BEAST.PRG: $(BUILD_DIR)/src/beast.prg
	@mkdir -p $(HD)
	cp $< $@

clean-all: clean
	rm -rf $(BUILD_DIR) $(CACHE) $(PROGS)

include $(AGTROOT)/makerules
