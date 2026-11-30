# ─────────────────────────────────────────────────────────────
#  NEBULA HUB — Makefile
#  Designed to run INSIDE the official OpenOrbis Docker container:
#    docker run --rm -w /workspace -v "$(pwd)":/workspace \
#      openorbisofficial/toolchain:latest make
#
#  Inside that container, OO_PS4_TOOLCHAIN is already set and
#  clang/clang++/lld are already on PATH with the correct PS4
#  musl libc + libc++ + SDL2 + PS4 stub libraries pre-built.
# ─────────────────────────────────────────────────────────────

TARGET      := x86_64-pc-freebsd12-elf
OO          := $(OO_PS4_TOOLCHAIN)
STUBS       := stubs

CXX         := clang++
LD          := clang++

CXXFLAGS := \
    -Iinclude \
    --target=$(TARGET) \
    -fPIC \
    -fno-exceptions \
    -fno-asynchronous-unwind-tables \
    -fno-unwind-tables \
    -fno-rtti \
    -std=c++17 \
    -O2 \
    -D__ORBIS__ \
    -D_DEFAULT_SOURCE \
    -D_BSD_SOURCE \
    -D_POSIX_C_SOURCE=200809L \
    -isysroot $(OO) \
    -isystem $(OO)/include/c++/v1 \
    -isystem $(OO)/include \
    -Isrc \
    -rtlib=compiler-rt \
    --unwindlib=libunwind

# ── Why these stub files exist ──────────────────────────────────
# This toolchain genuinely does not ship crtbegin.o, crtend.o, or
# libgcc.a (confirmed by an exhaustive filesystem search — they do
# not exist anywhere in the image). Every previous attempt to work
# around their absence (-nostartfiles, -nodefaultlibs) suppressed
# clang's STANDARD default linking behavior far more broadly than
# intended, and very likely produced a non-standard .dynamic/segment
# layout as a side effect — this toolchain's own readelf cannot even
# read our .dynamic section ("Non-Sony ELF's are not supported"),
# which is a strong sign something about our link is already
# unusual before create-eboot ever touches it.
#
# Instead of suppressing clang's defaults, this satisfies the two
# missing pieces with harmless empty placeholders, so clang links
# EVERYTHING else — crt1.o/crti.o/crtn.o selection, dynamic section
# population, segment layout — exactly the normal, standard way it
# always does, which is far more likely to match what create-eboot
# actually expects to parse.
LDFLAGS := \
    --target=$(TARGET) \
    -fuse-ld=lld \
    -isysroot $(OO) \
    -B$(STUBS) \
    -L$(STUBS) \
    --unwindlib=libunwind \
    -Wl,--eh-frame-hdr \
    -Wl,-pie \
    -Wl,-z,max-page-size=0x4000 \
    -Wl,-z,relro \
    -Wl,--script=$(OO)/link.x \
    -L$(OO)/lib

LIBS := \
    -lSDL2 \
    -lSDL2_image \
    -lSceNet \
    -lSceNetCtl \
    -lSceAudioOut \
    -lSceHttp \
    -lSceSsl \
    -lScePad \
    -lSceUserService \
    -lSceSystemService \
    -lSceVideoOut \
    -lpthread \
    -lkernel \
    -lc \
    -lc++

SRCS := \
    src/main.cpp \
    src/db/database.cpp \
    src/net/fetcher.cpp \
    src/input/controller.cpp \
    src/install/installer.cpp \
    src/ui/renderer.cpp \
    src/ui/screens.cpp

OBJS := $(SRCS:.cpp=.o)

.PHONY: all clean eboot fself gp4 pkg stubs

all: eboot.bin
	@echo "eboot.bin built — GP4/PKG step handled separately until the real tool syntax is confirmed."

# Real crt1.o/crti.o/crtn.o copied from the toolchain (confirmed to exist);
# crtbegin.o/crtend.o/libgcc.a created empty since the toolchain has none.
# All five end up in one directory so -B/-L have a single, unambiguous
# search path and clang's normal default startup-file logic just works.
stubs:
	mkdir -p $(STUBS)
	cp $(OO)/lib/crt1.o $(STUBS)/crt1.o
	cp $(OO)/lib/crti.o $(STUBS)/crti.o
	cp $(OO)/lib/crtn.o $(STUBS)/crtn.o
	echo "" | $(CXX) --target=$(TARGET) -isysroot $(OO) -x c++ -c -o $(STUBS)/crtbegin.o -
	echo "" | $(CXX) --target=$(TARGET) -isysroot $(OO) -x c++ -c -o $(STUBS)/crtend.o -
	ar rc $(STUBS)/libgcc.a
	ar rc $(STUBS)/libgcc_s.a

%.o: %.cpp
	$(CXX) $(CXXFLAGS) -c $< -o $@

eboot.elf: stubs $(OBJS)
	$(LD) $(LDFLAGS) $(OBJS) $(LIBS) -o $@

eboot.bin: eboot.elf
	$(OO)/bin/linux/create-eboot \
	    -in eboot.elf \
	    -out eboot.bin \
	    -paid 0x3800000000000011 \
	    -ptype fake

clean:
	rm -rf $(OBJS) eboot.elf eboot.bin project.gp4 $(STUBS)
