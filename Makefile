PREFIX ?= $(HOME)/.local

.PHONY: install uninstall test

install:
	install -Dm755 bin/pipe $(PREFIX)/bin/pipe

uninstall:
	rm -f $(PREFIX)/bin/pipe

test:
	./test/test.sh
