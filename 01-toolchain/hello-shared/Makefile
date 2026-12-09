# ---------------------------------------------------------------------------
# hello-shared: an executable (hello) that calls a function in libmessage.so
#
# Cross-compile:   make CROSS_COMPILE=aarch64-linux-gnu-
#   or:            export CROSS_COMPILE=aarch64-linux-gnu- ; make
# Bootlin:         make CROSS_COMPILE=aarch64-linux-
# ---------------------------------------------------------------------------

# Toolchain prefix. "?=" means: use the value from the environment or the
# command line if there is one, otherwise default to the Ubuntu cross-compiler.
CROSS_COMPILE ?= aarch64-linux-gnu-

CC      := $(CROSS_COMPILE)gcc
CFLAGS  ?= -Wall -Wextra -O2
LDFLAGS ?=

LIB_NAME := message
LIB      := lib$(LIB_NAME).so
APP      := hello

.PHONY: all clean

# Default target (the first one in the file): build both artifacts.
all: $(APP) $(LIB)

# 1) Library object: -fPIC = position-independent code, required for .so files.
message.o: message.c message.h
	$(CC) $(CFLAGS) -fPIC -c message.c -o message.o

# 2) Link the shared library. -soname records the name that programs
#    linked against it will store in their DT_NEEDED entry.
$(LIB): message.o
	$(CC) $(LDFLAGS) -shared -Wl,-soname,$(LIB) -o $(LIB) message.o

# 3) Application object.
main.o: main.c message.h
	$(CC) $(CFLAGS) -c main.c -o main.o

# 4) Link the application against the library *by name*:
#      -L.            search the current directory at LINK time
#      -lmessage      link against libmessage.so
#      -rpath $ORIGIN at RUN time, look in the directory that contains hello
#    "$$" is make's escape for a literal "$"; the single quotes stop the shell
#    from expanding $ORIGIN, so the linker receives the literal text $ORIGIN.
$(APP): main.o $(LIB)
	$(CC) $(LDFLAGS) -o $(APP) main.o -L. -l$(LIB_NAME) -Wl,-rpath,'$$ORIGIN'

clean:
	rm -f $(APP) $(LIB) *.o
