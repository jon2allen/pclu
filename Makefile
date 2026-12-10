# Makefile for Portable CLU

# To use this Makefile:
#   (a) Set the CLUHOME environment variable to the name of this directory.
#       Using the bash shell: export CLUHOME=`pwd`
#       Using the csh shell:  setenv CLUHOME `pwd`
#   (b) If you are using "make install", edit the definition of INSTALL_DIR.
#   (c) Type "make" 
# If this Makefile does not work on your platform, follow the instructions
# in howto.install, which you can also read if you want to understand how
# this Makefile works.

# The following options have not been tested for this distribution.
#   (a) Using "make configure_G0" to get -G 0 libraries for debugging
#       (for building large programs on the mips or alpha platforms).
#   (b) Adding #define athena to CLUHOME/include/pclu_sys.h (to get
#       smaller executables at the cost of some speed),

PLATFORM := $(shell uname -s | tr '[:upper:]' '[:lower:]')
CLUHOME := $(shell pwd)
export CLUHOME

EXEDIR = exe

CONFIGDIRS = cludent code/cmp code/cmpasm code/libasm code/libclu \
             code/sysasm code/sysclu debug driver util

CLEANDIRS  = cludent cmpclu code debug doc driver example lib sys util

G0_DIRS    = code/sysasm code/libasm code/libclu code/sysclu debug

INSTALL_DIR 	= /usr/local/pclu
INSTALL_FILES	= ./include ./lib/*.lib ./lib/*.spc ./lib/short.help \
		  ./code/include ./code/libpclu.a ./code/libpclu_opt.a \
		  ./cmp ./code/cmp/basic.types \
		  ./code/cmp/ccdbg.cmd* ./code/cmp/ccopt.cmd* \
		  ./clu.order ./doc/pclu.pdf ./doc/mini-pclu.pdf \
		  ${EXEDIR}/pclu ${EXEDIR}/plink ${EXEDIR}/cludent \
		  ./example ./elisp 
		# ./code/libpclu_debug.a ./driver

INSTALL_TAR_FILE = ../pclu-install.tar.Z
INSTALL_TARGZ_FILE = ../pclu-install.tar.gz

LN = /bin/ln -s
MV = /bin/mv -f
RM = /bin/rm -f
CP = /bin/cp

FLUFF = *~ *.old *.bak .*~ .*.old .*.bak

all: gc clu

# There are no per-platform Makefiles any more: each directory has one
# Makefile that works on Linux, FreeBSD and macOS.  "configure" is kept so
# that old habits (and scripts) still work.
configure:
	echo Nothing to configure: one Makefile per directory serves all platforms

# Object files and libraries are built inside the source tree, so a tree must
# not be reused for a different OS.  The first build records the OS in
# .built-for; a later build on another OS stops with instructions.
STAMP = .built-for

checkplatform:
	@if [ -f ${STAMP} ] && [ "`cat ${STAMP}`" != "${PLATFORM}" ]; then \
	    echo "This tree was built for `cat ${STAMP}`, but this is ${PLATFORM}." >&2; \
	    echo "Run 'make clean-platform' first (or use a separate clone)." >&2; \
	    exit 1; \
	fi
	@echo ${PLATFORM} > ${STAMP}

# Remove everything that depends on the platform: objects, libraries, the
# compiler binaries, the configured garbage collector and the stamp.
clean-platform:
	-for i in ${CLEANDIRS}; do (cd $$i && $(MAKE) veryclean) >/dev/null 2>&1; done
	find code cludent lib debug driver util -name '*.o' -not -path 'code/gc*/*' -exec ${RM} {} +
	${RM} code/libpclu_opt.a code/libpclu_debug.a code/libpclu_g.a code/libgc.a
	${RM} ${EXEDIR}/pclu ${EXEDIR}/cludent
	cd code/gc && ( [ -f config.status ] && $(MAKE) distclean || true )
	${RM} ${STAMP}

gc: checkplatform
	echo Installing and testing the garbage collector
	cd code/gc; \
	if [ ! -f config.status ]; then \
		./configure --enable-static --disable-shared --disable-parallel-mark CFLAGS="-fcommon -w"; \
	fi && $(MAKE) && $(MAKE) gctest && ./gctest
	./switch_gc.sh `basename \`readlink code/gc\` | sed s/^gc-//`

clu: checkplatform libpclu compiler clulibs cludent # PCLU debugger

configure_G0:
	for i in ${G0_DIRS}; \
	   do (cd $$i; sed -e '/DEBUG/s/-G 4/-G 0/' Makefile > Makefile.G0; ${MV} Makefile.G0 Makefile) \
	   done; \
	cd code/cmp ; sed -e 's/-G 4/-G 0/' ccdbg.cmd > ccdbg.cmd.G0; ${MV} ccdbg.cmd.G0 ccdbg.cmd

configure_G4:
	for i in ${G0_DIRS}; \
	   do (cd $$i; sed -e '/DEBUG/s/-G 0/-G 4/' Makefile > Makefile.G4; ${MV} Makefile.G4 Makefile) \
	   done; \
	cd code/cmp ; sed -e 's/-G 0/-G 4/' ccdbg.cmd > ccdbg.cmd.G4; ${MV} ccdbg.cmd.G4 ccdbg.cmd

libpclu:
	echo Creating library of optimized CLU system code for the C linker.
	cd code; $(MAKE) optlib

compiler:
	echo Building and installing the pclu compiler
	echo Assumes that CLUHOME is set properly
	cd code/cmp; $(MAKE)
	${MV} code/cmp/pclu $(EXEDIR)/pclu

clulibs:
	echo Building CLU runtime libraries
	cd lib; $(MAKE)

debugger:
	echo Creating library of debuggable CLU system code for the C linker.
	cd code; $(MAKE) debuglib

PCLU:
	echo 'Building and installing the PCLU driver (an alternative to pclu/plink)'
	cd driver; $(MAKE) PCLU
	${MV} driver/PCLU $(EXEDIR)/PCLU

install:
	echo Installing PCLU in ${INSTALL_DIR}
	tar cf - ${INSTALL_FILES} | (cd ${INSTALL_DIR}; tar xf -)

install-tar-z:
	tar cfv - ${INSTALL_FILES} | compress > ${INSTALL_TAR_FILE}

install-tar-gz:
	tar cfv - ${INSTALL_FILES} | gzip -c > ${INSTALL_TARGZ_FILE}

example: fictitious_file
	cd example; $(MAKE)
	cd example/debug; $(MAKE)
	cd example/profile; $(MAKE)

cludent: fictitious_file
	cd cludent; $(MAKE)
	${MV} cludent/cludent $(EXEDIR)/cludent

newcompiler:
	cd cmpclu; $(MAKE)
	$(MAKE) compiler

cdebugger:
	cd code; $(MAKE) cdebuglib

fictitious_file:

clean:
	for i in ${CLEANDIRS}; do (cd $$i; $(MAKE) clean); done
	${RM} ${FLUFF}
	cd ${EXEDIR}; ${RM} ${FLUFF}

veryclean:
	${RM} ${FLUFF}
	for i in ${CLEANDIRS}; do (cd $$i; $(MAKE) veryclean); done
	cd ${EXEDIR}; ${RM} pclu cludent liblst PCLU ${FLUFF}
