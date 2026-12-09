# Makefile for tps - a tmux session in a popup.
#
# Targets: help, install, uninstall, test, check, book, book-serve, book-open,
# book-clean, clean.

PREFIX  ?= /usr/local
BINDIR  ?= $(PREFIX)/bin
SHAREDIR ?= $(PREFIX)/share/tps
BASHCOMPDIR ?= $(PREFIX)/share/bash-completion/completions
MAN1DIR ?= $(PREFIX)/share/man/man1
DESTDIR ?=
MDBOOK  ?= mdbook

BOOK_DIR = doc
BOOK_OUT = $(BOOK_DIR)/book

.PHONY: help install uninstall test check man book book-serve book-open book-clean clean

help:
	@printf 'tps - a tmux session in a popup\n\n'
	@printf 'Usage: make <target>\n\n'
	@printf 'Targets:\n'
	@printf '  help          This text.\n'
	@printf '  install       Install tps, its bash completion and the example bindings.\n'
	@printf '  uninstall     Remove the files that install wrote.\n'
	@printf '  test          Run the test suite on a private tmux server.\n'
	@printf '  check         Syntax check of the script, the examples and the tests.\n'
	@printf '  man           Show the manual page, doc/tps.1.\n'
	@printf '  book          Build the mdbook site into $(BOOK_OUT).\n'
	@printf '  book-serve    Serve the book on http://localhost:3000 and reload on save.\n'
	@printf '  book-open     Open the built book in a browser.\n'
	@printf '  book-clean    Remove the built book.\n'
	@printf '  clean         Remove temporary files.\n\n'
	@printf 'Variables: PREFIX, BINDIR, SHAREDIR, BASHCOMPDIR, MAN1DIR, DESTDIR, MDBOOK.\n'

install:
	@command -v tmk >/dev/null 2>&1 || \
		printf 'warning: tmk not found on PATH; tps runs without it.\n'
	@mkdir -p "$(DESTDIR)$(BINDIR)" "$(DESTDIR)$(SHAREDIR)" \
		"$(DESTDIR)$(BASHCOMPDIR)" "$(DESTDIR)$(MAN1DIR)"
	install -m 0755 tps "$(DESTDIR)$(BINDIR)/tps"
	install -m 0644 tps-bindings.conf "$(DESTDIR)$(SHAREDIR)/tps-bindings.conf"
	install -m 0644 completion/tps.bash "$(DESTDIR)$(BASHCOMPDIR)/tps"
	install -m 0644 doc/tps.1 "$(DESTDIR)$(MAN1DIR)/tps.1"
	@printf 'installed: %s\n' "$(DESTDIR)$(BINDIR)/tps"
	@printf 'completion: %s\n' "$(DESTDIR)$(BASHCOMPDIR)/tps"
	@printf 'man page: %s\n' "$(DESTDIR)$(MAN1DIR)/tps.1"
	@printf 'bindings example: %s\n' "$(DESTDIR)$(SHAREDIR)/tps-bindings.conf"
	@printf 'to use it: mkdir -p ~/.config/tps && cp %s ~/.config/tps/bindings\n' \
		"$(DESTDIR)$(SHAREDIR)/tps-bindings.conf"

uninstall:
	rm -f "$(DESTDIR)$(BINDIR)/tps"
	rm -f "$(DESTDIR)$(SHAREDIR)/tps-bindings.conf"
	rm -f "$(DESTDIR)$(BASHCOMPDIR)/tps"
	rm -f "$(DESTDIR)$(MAN1DIR)/tps.1"
	@rmdir "$(DESTDIR)$(SHAREDIR)" 2>/dev/null || true
	@printf 'removed: %s\n' "$(DESTDIR)$(BINDIR)/tps"

test:
	@bash test/test.sh

check:
	@bash -n tps && printf 'ok: tps\n'
	@for f in examples/*.sh; do bash -n "$$f" || exit 1; done
	@printf 'ok: examples\n'
	@bash -n test/test.sh && printf 'ok: test/test.sh\n'
	@bash -n completion/tps.bash && printf 'ok: completion/tps.bash\n'
	@if command -v mandoc >/dev/null 2>&1; then \
		mandoc -T lint -W warning doc/tps.1 && printf 'ok: doc/tps.1\n'; \
	else \
		printf 'skip: doc/tps.1 (no mandoc)\n'; \
	fi

man:
	@man -l doc/tps.1

book:
	@command -v "$(MDBOOK)" >/dev/null 2>&1 || { \
		printf 'mdbook is not installed. Install it with:\n'; \
		printf '  cargo install mdbook\n'; \
		printf 'or see https://rust-lang.github.io/mdBook/guide/installation.html\n'; \
		exit 3; }
	"$(MDBOOK)" build "$(BOOK_DIR)"
	@printf 'book: %s/index.html\n' "$(BOOK_OUT)"

book-serve:
	@command -v "$(MDBOOK)" >/dev/null 2>&1 || { \
		printf 'mdbook is not installed. Install it with: cargo install mdbook\n'; \
		exit 3; }
	"$(MDBOOK)" serve "$(BOOK_DIR)" --open

book-open:
	@if [ -f "$(BOOK_OUT)/index.html" ]; then \
		printf 'open: %s/index.html\n' "$(BOOK_OUT)"; \
		if command -v xdg-open >/dev/null 2>&1; then xdg-open "$(BOOK_OUT)/index.html"; \
		elif command -v open >/dev/null 2>&1; then open "$(BOOK_OUT)/index.html"; \
		else printf 'open this file in a browser: %s/index.html\n' "$(BOOK_OUT)"; fi; \
	else \
		printf 'no book yet; run: make book\n'; \
		exit 1; \
	fi

book-clean:
	rm -rf "$(BOOK_OUT)"
	@printf 'removed: %s\n' "$(BOOK_OUT)"

clean:
	rm -rf "$(BOOK_OUT)" test/tmp-config
	@printf 'clean\n'
