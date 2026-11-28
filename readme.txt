==============================================================================
                  SHADOW OF THE BEAST - Atari STE port
                             version 0.7.2
==============================================================================

A personal port of Shadow of the Beast (Amiga, Psygnosis /
Reflections, 1989) to the Atari STE with 4 MB of memory. The port follows
the original as closely as possible: same levels, same enemies, same speeds
and animations, original music and sound effects. Built with AGT (Atari
Game Tools, by Douglas Little), developed and tested under the Hatari
emulator. A sibling of the Atari Falcon030 port.

The game's data are not provided: bring your own copy of the game. A tool
run on a PC or a Mac makes the data files from your disks (see 2). This
project is not affiliated with or endorsed by the rights holders of the game.


------------------------------------------------------------------------------
1. THE GAME
------------------------------------------------------------------------------

Abducted as a child by the priests of the Beast Lord Maletoth, Aarbron was
turned into a beast warrior in his service. The day he witnesses a man being
put to death - his own father - his memory comes back: he sets out for
revenge.

The whole of the original game:
  - the introduction and its painting, the title screen;
  - the plains, with their enemies and parallax scrolling;
  - the well and its underground passage;
  - the tree house and its caverns (keys, levers, teleporter, potions,
    guardians);
  - the castle (torch, hydra), then the jetpack flight and its boss;
  - the final plains, the final fight and the end screen.
Between levels: loading screens with the original scrolling texts.


------------------------------------------------------------------------------
2. REQUIREMENTS
------------------------------------------------------------------------------

  - Atari STE or Mega STE (8 MHz, its cache off), with its Blitter;
  - 4 MB of memory;
  - colour monitor or TV (RGB, PAL 50 Hz);
  - hard disk or memory card (about 3.5 MB of data);
  - your own copy of the game (below).

Installation: two ways, on a PC or a Mac (below, under a minute) or on the
Atari itself (INSTALL.PRG, further below, about 30 minutes).
  1. On a PC or a Mac, with Python 3 and its packages numpy, pillow and
     capstone, put your disks in a folder: either the 2 IPF images of the
     original disks (DISK1.IPF, DISK2.IPF), or the files of a WHDLoad install
     (Init, Disk.1, Disk.2). The US (NTSC) and the European (PAL, SPS 1357)
     releases are recognised; any other files are refused. Recommended: the
     package machine68k too (pip install machine68k), for the faster music
     mixer of the plains, the title screen, the castle and the jetpack
     (SONPREP*.BIN); without it, the game uses the slower one.
  2. Run, from the folder of the conversion tool:
       python3 tools-py/install_ste.py <your disks> <folder of the game>
     Optional third argument: your own picture of the painting of the
     introduction (PNG, BMP...), instead of the 16-colour one of the disks.
     It takes less than a few minutes.
  3. Copy BEASTSTE.PRG, BEAST2P.PRG and the data files written (.BIN, .COR,
     .PCS) into the same folder of the Atari (any folder), then run
     BEASTSTE.PRG (or BEAST2P.PRG, the faster version) from the
     desktop.

Or on the Atari, with INSTALL.PRG (no other computer needed):
  1. Put in one folder of the hard disk or memory card: BEASTSTE.PRG,
     BEAST2P.PRG, INSTALL.PRG, and your disks, as DISK1.IPF and DISK2.IPF or as INIT, DISK.1
     and DISK.2 (same releases as above). Optional: PAINTING.BMP (640 x 400,
     24 bits), your own picture of the painting of the introduction.
  2. Run INSTALL.PRG. It needs 3.5 MB of free memory (a 4 MB machine, with few
     accessories or AUTO programs: it says so at the start; if it does not
     fit, use a PC or a Mac) and 24 MB free on the drive during the
     installation. It takes about 30 minutes on an STE, half that on a Mega
     STE. Nothing is written next
     to the game before the end, and any other disks are refused.
  3. Run BEASTSTE.PRG (or BEAST2P.PRG). You can then remove your disks' files
     from the folder.

Two programs, the same game:
  BEASTSTE.PRG   the full colours of the plains (16 per line);
  BEAST2P.PRG    a faster version: the trees of the plains drawn with fewer
                 colours (2 + 2 bitplanes), smoother in the forests (about
                 95 % of the frames on time in combat, against 90 %).

At startup, a text screen shows the machine found (computer, processor and
its frequency, TOS, monitor, memory, Blitter). If the machine is not
suitable (not an STE or Mega STE, monochrome monitor, less than 4 MB, no
Blitter), it says what is missing and returns to the desktop after a key
press.

  BEASTSTE.PRG             the program
  BEAST2P.PRG              the faster version (see above)
  PSY, REFL, TITRE,
  TABLEAU .PCS             introduction screens (PhotoChrome images)
  TITREL.BIN               title screen logo
  TABLES.BIN               small tables of the game
  PLAINM8.BIN              the plains (scenery)
  MUR2P.BIN                grass and wall of the plains
  TITRE2D.BIN, ARBRE2P.BIN title screen (clouds and airship, big tree)
  OBJETS.BIN, OBJFIN.BIN   hero, enemies and objects (plains, final plains)
  PP2P.BIN, OBJ2P.BIN,
  OBJF2P.BIN               trees and objects of BEAST2P.PRG
  SONPREP.BIN, SONPREP1.BIN,
  SONPREPC.BIN, SONPREPJ.BIN music prepared for the faster mixer (plains,
                           title screen, castle, jetpack)
  BEAST.RND                written by the game at each start (the airship
                           of the title screen starts at another place)
  SOUTERR6.BIN             the tree, the well and the caverns
  CHATEAU.BIN              the castle
  JETPACK.BIN              the jetpack flight
  CH*.BIN                  loading screens
  CRANE.BIN, FELIC.BIN     game over and congratulations screens
  SON*.BIN, SON*.COR       music and sound banks (one per level)


------------------------------------------------------------------------------
3. CONTROLS
------------------------------------------------------------------------------

Joystick (port 1), STE / Jaguar joypad (port A) or keyboard (arrow keys):

  Left / right        walk (the scenery scrolls)
  Up                  jump; climb a ladder, go through a door
  Down                crouch; climb down a ladder
  Fire / Space        punch (or shoot, with the weapon / the jetpack)
  Down + fire         crouching punch
  Fire while jumping  flying kick
  Esc                 in game or on a loading screen: quit the game (back
                      to the title screen); on the title screen: back to
                      the desktop

Joypad: A = fire, B = jump, C = jump then flying kick; on the title
screen, keys 1 / 2 / 3 = difficulty.

During the introduction: fire, Space or Return to skip to the painting,
Esc to skip the introduction.


------------------------------------------------------------------------------
4. TITLE SCREEN
------------------------------------------------------------------------------

Below the BEAST logo, the DIFFICULTY selector:
  left / right (or keys 1 / 2 / 3, also on the joypad) = change the value,
  fire = start the game.

  Normal       as in the original.
  Easy         10 extra energy points.
  Story        30 extra energy points, to see the whole game.


------------------------------------------------------------------------------
5. FEATURES OF THE PORT
------------------------------------------------------------------------------

  - Built on AGT (Atari Game Tools): screens, hardware scrolling, vertical
    blank and keyboard / joystick services; the game engine itself is
    written for the port, in C++ and 68000 assembly.
  - Plains: hardware fine scrolling of the STE and a display list
    (Timer B) that changes the 16 colours from line to line, for the
    parallax background bands, the foreground and the fence; hero,
    enemies and objects drawn by the Blitter.
  - Caverns, castle and jetpack: tile engine that only redraws what
    changed (a still camera costs almost nothing); the well scrolls
    vertically.
  - Game logic at a fixed 50 Hz, like the PAL Amiga: the original speeds,
    timers and animations are kept as they are; display aims at 25
    frames/s, as on the Amiga.
  - Original music and sound effects: David Whittaker's player runs on the
    68000; the 4 Paula voices are mixed by the 68000 into the STE DMA sound
    (6258 Hz stereo). On the plains, the title screen, in the castle and
    during the jetpack flight, the notes of the music are prepared in
    advance (SONPREP*.BIN, made with the other data files): mixing them
    costs about a third less of the 68000's time. The jetpack's shots
    make no sound (it slowed the flight down too much).
  - Introduction in PhotoChrome images (many colours per line), with the
    original fades.
  - Data loaded per level, like the original, to fit in 4 MB; compressed
    files (3.4 MB instead of 11.8), read while the loading screen text
    scrolls.
  - Mega STE: run at 8 MHz without its cache, like an STE; the PhotoChrome
    introduction has its own Mega STE timing.
  - Clean return to the desktop (video, palette, sound and keyboard
    restored).

Notes (development version):
  - several configurations have only been tested under emulation (real
    machines: TOS versions, Mega STE, monochrome monitor).


------------------------------------------------------------------------------
6. CREDITS
------------------------------------------------------------------------------

Shadow of the Beast (Amiga, 1989)
  Publisher ............. Psygnosis
  Developer ............. Reflections
  Programming ........... Martin Edwards
  Graphics .............. Paul Howarth
  Music and sound ....... David Whittaker
  Cover art and logo .... Roger Dean

All graphics, music, sounds, texts and game design are those of the
original and belong to their authors and rights holders. This port is a
personal learning project, non-commercial; it holds none of the game's
graphics, music or texts, which are made from the player's own copy.

Third-party code the port directly relies on
  - AGT, Atari Game Tools (Douglas Little, "dml"): the system layer of the
    program (machine set-up and restoration, display, vertical blank,
    keyboard and joystick) and its minimal start-up and link; the
    PhotoChrome display routine of the introduction is adapted from its
    module.
  - David Whittaker's music player (68000 code from the original): run
    as is on the STE; only its accesses to the Amiga hardware are
    redirected to the Paula emulation.
  - The original game code (Reflections): the game routines (movement,
    enemies, collisions, scenario) were studied by disassembly and
    rewritten; tables and values are taken as they are. The analysis was
    done for the Falcon030 port and is shared with it.
  - ByteKiller: decompression of the original files is a transcription of
    the routine in the game's bootblock (conversion tool only, not in the
    program).

Inspiration
  - LSPlayerSTE (shazz, https://github.com/shazz/LSPlayerSTE): the idea of
    the faster music mixer (the notes resampled in advance, on a PC or a
    Mac or by INSTALL.PRG, then mixed four samples at a time) comes from
    this player. Its format and code are not used: the music of Beast keeps
    David Whittaker's own player, and the mixer was written for it.

Tools used (not included in the program)
  - AGT tools: RMAC assembler, PhotoChrome converter and other host tools;
  - gcc 4.6.4 and binutils m68k-atari-mint (cross-compiler packages by
    Thorsten Otto), MiNTLib headers, fdlibm;
  - Hatari: Atari emulator; EmuTOS: free TOS;
  - FS-UAE: Amiga emulator (analysis of the original);
  - WHDLoad: installable version of the original, one of the sources of the
    data;
  - Capstone (disassembler), machine68k (68000 emulator for Python),
    lhasa, Python, NumPy, Pillow.
