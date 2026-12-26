# Makefile for KeyboardLock

.PHONY: all build test install clean

APP := build/KeyboardLock.app
INSTALL_DIR ?= /Applications

all: build

build:
	./scripts/build.sh

test:
	./scripts/test.sh

install: build
	ditto "$(APP)" "$(INSTALL_DIR)/KeyboardLock.app"
	@echo "✓ Installed $(INSTALL_DIR)/KeyboardLock.app"

clean:
	rm -rf build
