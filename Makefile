# FastCOBOL - "Fast" is a relative term.

COBC      ?= cobc
# AUTHOR. and DATE-WRITTEN. are "obsolete". So is everything else here.
COBFLAGS  ?= -Wall -Wno-obsolete -I copybooks -I app
BIN       := bin/fastcobol
MAIN      := src/FASTCOBOL.cob
SOURCES   := $(MAIN) $(filter-out $(MAIN),$(wildcard src/*.cob)) $(wildcard app/*.cob)
COPYBOOKS := $(wildcard copybooks/*.cpy) $(wildcard app/*.cpy)
PORT      ?= 8000

.PHONY: build run test clean

build: $(BIN)

$(BIN): $(SOURCES) $(COPYBOOKS)
	@mkdir -p bin
	$(COBC) -x $(COBFLAGS) -o $@ $(SOURCES)

run: build
	FASTCOBOL_PORT=$(PORT) ./$(BIN)

test: build
	bash tests/e2e.sh

clean:
	rm -rf bin/* items.dat*
