# ======================================================================
#  CoreMark-PRO for Aquila
# ======================================================================
#  make                 build all nine workloads
#  make <workload>      build one, e.g. `make zip-test`
#  make clean           remove build/
#
#  Each workload <w> produces exactly three files:
#      build/<w>/<w>.elf   build/<w>/<w>.map   build/<w>/<w>.objdump
#  Objects and libelibc.a are compiled into build/obj/<w>/ and deleted as
#  soon as <w>.elf is linked, so nothing is left in the source tree and no
#  object can be reused across a flag change: every build starts clean.
#
#  Run rule 3 (README.md): "All workloads within CoreMark-Pro must be compiled
#  with the same flags and linked with the same flags." So every compiler
#  option, the C library, the extra libraries and the linker script below are
#  shared by all nine. What differs per workload is only what upstream's own
#  per-benchmark .mak files set: the sources, their include directories and
#  the benchmark's configuration defines.
#
#  Based on CoreMark's Makefile for Aquila by Chun-Jen Tsai (Aug/28/2025);
#  CoreMark-PRO port by CY HSU (Apr/18/2026).
# ======================================================================

WORKLOADS = core cjpeg-rose7-preset linear_alg-mid-100x100-sp loops-all-mid-10k-sp \
            nnet_test parser-125k radix2-big-64k sha-test zip-test

# ======================================================================
# tools
RISCV_ABI = -march=rv32ima_zicsr_zifencei -mabi=ilp32

CROSS  = riscv32-unknown-elf
CCPATH = $(RISCV)/bin

CC = $(CCPATH)/$(CROSS)-gcc
LD = $(CCPATH)/$(CROSS)-ld
AR = $(CCPATH)/$(CROSS)-ar
OD = $(CCPATH)/$(CROSS)-objdump
SP = $(CCPATH)/$(CROSS)-strip

# libgcc and newlib for this target. Ask the compiler about plain rv32im/ilp32 rather than
# $(RISCV_ABI): gcc's multilib matching is exact, so rv32ima_zicsr_zifencei matches no variant
# and falls back to the toolchain's default, which on an rv32imad toolchain is hard-float and
# lacks the soft-float helpers (__adddf3, ...) this FPU-less core needs. This finds
# .../rv32im/ilp32 on a multilib toolchain and the base directories on one built for rv32im
# alone, so nothing needs editing when the toolchain or its version changes.
LIB_ABI = -march=rv32im -mabi=ilp32
GCC_LIB = $(shell $(CC) $(LIB_ABI) -print-libgcc-file-name)
NEWLIB  = $(abspath $(dir $(shell $(CC) $(LIB_ABI) -print-file-name=libm.a)))
ifneq ($(MAKECMDGOALS),clean)
ifneq ($(words $(wildcard $(GCC_LIB) $(NEWLIB)/libm.a)),2)
$(error no soft-float libgcc.a/libm.a for $(LIB_ABI) under RISCV=$(RISCV) -- is $(CC) a riscv32 cross compiler?)
endif
endif

# ======================================================================
# flags, the same for every workload
#
# Three options exist to build upstream's sources unmodified (coremarkpro.md5) with gcc 14+:
#   -std=gnu17  linpack.c uses K&R declarations (`int idamax();`), which C23 -- gcc 15's
#               default -- reads as "takes no arguments".
#   -Wno-error=implicit-function-declaration
#               ezxml.c calls vsnprintf without including stdio.h, and zip_darkmark.c calls
#               fclose instead of th_fclose. gcc 14 made an implicit declaration an error;
#               it is a warning again here. elibc has vsnprintf; fclose is in al_compat.c.
# FLAGS_STR, the compiler flags the benchmark prints in its report, is built from CCFLAGS,
# the workload's include directories, XCFLAGS and the workload's defines, in that order.
LIBC = elibc
CCFLAGS = -Wall -O3 -I$(LIBC) -fno-builtin $(RISCV_ABI) -mstrict-align -fno-inline-small-functions \
          -std=gnu17 -Wno-error=implicit-function-declaration \
          -Imith/al/include -Imith/include -Imith/al/fdlibm
XCFLAGS = -DFAKE_FILEIO=0 -DHAVE_FILEIO=0 -DHAVE_SYS_STAT_H=0 -DHAVE_PTHREAD=0 \
          -DUSE_NATIVE_PTHREAD=0 -DUSE_SINGLE_CONTEXT=1 -DHAVE_STDRUP=0 \
          -DSTUB_STAT=1 -DNO_ALIGNED_MALLOC=1 -DNO_ALIGNED_ALLOC \
          -DUSE_CLOCK=1 -DHOST_EXAMPLE_CODE=1

# The C library, archived into libelibc.a; the linker pulls only the members a workload
# needs. al_stub.c stubs out the file I/O layer (there is no filesystem); al_compat.c and
# ctype.c supply the few standard names upstream sources use that elibc otherwise lacks.
LIBC_SRC = $(LIBC)/crt0.c $(LIBC)/stdio.c $(LIBC)/stdlib.c $(LIBC)/string.c $(LIBC)/time.c \
           $(LIBC)/uart.c $(LIBC)/ctype.c al_stub.c al_compat.c

# Searched after elibc, so only symbols still unresolved come from them: the single-precision
# workloads take sinf/cosf/sqrtf/expf from newlib's libm, which fdlibm (double only) lacks.
LIBS = -L$(NEWLIB) -lm

# 1 MB of code, a 16 MB heap and a 64 KB stack in DDR; see link.ld.
LDSCRIPT = link.ld

# The mith harness, linked into every workload in this order.
MITH_SRC = mith/al/src/al_single.c mith/al/src/th_al.c mith/al/src/al_smp.c \
           $(wildcard mith/src/*.c) $(wildcard mith/al/fdlibm/*.c)

# ======================================================================
# per workload: sources, include directories, and the benchmark's configuration defines,
# following upstream's per-benchmark .mak files. The workload's own workloads/<w>/<w>.c is
# always first. Workloads named -sp are single precision (USE_FP32); the other FP ones are
# upstream's default, double precision.

core_SRC  = $(wildcard benchmarks/core/*.c)
core_INC  = -Ibenchmarks/core

# The input image is compiled in (USE_PRESET), since there is no filesystem to read it from.
cjpeg-rose7-preset_SRC  = $(wildcard benchmarks/consumer_v2/cjpeg/*.c ) \
                          $(wildcard benchmarks/consumer_v2/cjpeg/data/Rose256_bmp.c)
cjpeg-rose7-preset_INC  = -Ibenchmarks/consumer_v2/cjpeg -Ibenchmarks/consumer_v2/cjpeg/data
cjpeg-rose7-preset_DEFS = -DSELECT_PRESET_ID=1 -DUSE_PRESET

linear_alg-mid-100x100-sp_SRC  = benchmarks/fp/linpack/linpack.c benchmarks/fp/linpack/ref/inputs_f32.c
linear_alg-mid-100x100-sp_INC  = -Ibenchmarks/fp/linpack
linear_alg-mid-100x100-sp_DEFS = -DUSE_FP32=1

loops-all-mid-10k-sp_SRC  = benchmarks/fp/loops/loops.c \
                            $(addprefix benchmarks/fp/loops/ref-sp/,1k.c 10k.c 100k.c 1kdot.c 10kdot.c 100kdot.c 100.c 32.c)
loops-all-mid-10k-sp_INC  = -Ibenchmarks/fp/loops
loops-all-mid-10k-sp_DEFS = -DUSE_FP32=1

nnet_test_SRC = benchmarks/fp/nnet/nnet.c benchmarks/fp/nnet/ref/letters.c benchmarks/fp/nnet/ref/1letter.c
nnet_test_INC = -Ibenchmarks/fp/nnet

parser-125k_SRC  = benchmarks/darkmark/parser/parser.c benchmarks/darkmark/parser/ezxml.c
parser-125k_INC  = -Ibenchmarks/darkmark/parser
parser-125k_DEFS = -DEZXML_NOMMAP=1

# Upstream's preset build: only the 64K data set the workload uses (index 3), with
# fp/preset/fake_3.c standing in for the other five. Compiling all six adds ~3 MB to the ELF.
radix2-big-64k_SRC  = benchmarks/fp/fft_radix2/fft_radix2.c benchmarks/fp/fft_radix2/ref/data3_big.c \
                      benchmarks/fp/preset/fake_3.c
radix2-big-64k_INC  = -Ibenchmarks/fp/fft_radix2
radix2-big-64k_DEFS = -DSELECT_PRESET=1

sha-test_SRC = benchmarks/darkmark/sha/sha256.c benchmarks/darkmark/sha/shabench.c
sha-test_INC = -Ibenchmarks/darkmark/sha

ZLIB = benchmarks/darkmark/zip/zlib-1.2.8
zip-test_SRC  = benchmarks/darkmark/zip/zip_darkmark.c \
                $(addprefix $(ZLIB)/,adler32.c crc32.c deflate.c infback.c inffast.c inflate.c \
                                     inftrees.c trees.c zutil.c compress.c uncompr.c gzclose.c gzlib.c)
zip-test_INC  = -I$(ZLIB)
zip-test_DEFS = -DMITH_MEMORY_ONLY_VERSION=1

# ======================================================================
# rules

.PHONY: all clean $(WORKLOADS)
all: $(WORKLOADS)

clean:
	rm -rf build

# $(1) = workload name
define WORKLOAD_RULES
$(1)_OBJDIR  := build/obj/$(1)
$(1)_CFLAGS  := $$(strip $$(CCFLAGS) $$($(1)_INC))
$(1)_XCFLAGS := $$(strip $$(XCFLAGS) $$($(1)_DEFS))
$(1)_OBJS    := $$(patsubst %.c,$$($(1)_OBJDIR)/%.o,workloads/$(1)/$(1).c $$(MITH_SRC) $$($(1)_SRC))
$(1)_LOBJS   := $$(patsubst %.c,$$($(1)_OBJDIR)/%.o,$$(LIBC_SRC))

$(1): build/$(1)/$(1).elf

$$($(1)_OBJDIR)/%.o: %.c
	@mkdir -p $$(@D)
	$$(CC) $$($(1)_CFLAGS) $$($(1)_XCFLAGS) -DFLAGS_STR=\""$$($(1)_CFLAGS) $$($(1)_XCFLAGS)"\" -c $$< -o $$@

$$($(1)_OBJDIR)/libelibc.a: $$($(1)_LOBJS)
	$$(AR) r $$@ $$^

build/$(1)/$(1).elf: $$($(1)_OBJS) $$($(1)_OBJDIR)/libelibc.a
	@mkdir -p $$(@D)
	$$(LD) -L$$($(1)_OBJDIR) -Map=build/$(1)/$(1).map -T$$(LDSCRIPT) $$($(1)_OBJS) -lelibc $$(LIBS) $$(GCC_LIB) -o $$@
	$$(OD) -d $$@ > build/$(1)/$(1).objdump
	$$(SP) -g $$@
	rm -rf $$($(1)_OBJDIR)
	-@rmdir build/obj 2>/dev/null || true
endef

$(foreach w,$(WORKLOADS),$(eval $(call WORKLOAD_RULES,$(w))))
