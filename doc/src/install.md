# Install

## What you need

- bash 4 or newer.
- tmux 3.4 or newer. This version has `display-popup`, `display-menu` and the session options that `tps` uses.
- A terminal inside tmux, for the commands that open a popup.

`tps` needs nothing else. It is one bash script with no other library. `tmk` is a friendly neighbour, not a dependency: `tps` calls tmux itself. See [Design](design.md).

## Make

From the root of the repository:

```sh
make install          # copy the script, PREFIX=/usr/local by default
make uninstall        # remove it again
make test             # run the test suite
make check            # syntax check of the script, the examples and the tests
make help             # list every target
```

`make install` puts the script in `$PREFIX/bin/tps`, the bash completion in `$PREFIX/share/bash-completion/completions/tps`, the manual page in `$PREFIX/share/man/man1/tps.1` and the example bindings in `$PREFIX/share/tps/tps-bindings.conf`. Set `PREFIX` to install in another place, and `DESTDIR` to build a package:

```sh
make install PREFIX=$HOME/.local
```

Make sure that `$PREFIX/bin` is on your `PATH`.

The install prints a warning when `tmk` is not on `PATH`. The install still succeeds: `tps` runs without `tmk`.

## The manual page

`make install` also copies `doc/tps.1`, so `man tps` gives the full text: every command, every option, the exit codes, the `@tum-*` options, the environment and examples. Without an install, read it with `make man`, or with `man -l doc/tps.1`. Set `MAN1DIR` to install it in another place.

## Completion

The bash completion comes with the repository in `completion/tps.bash`. `make install` copies it to the bash completion directory, where bash finds it by itself. Without an install, load it by hand:

```sh
source completion/tps.bash
```

See [Completion](completion.md) for what it finishes.

## Without make

One copy does the same job:

```sh
install -m 755 tps ~/.local/bin/tps
```

## Bindings

The example file holds four keys. Copy it to the place your tmux configuration reads:

```sh
mkdir -p ~/.config/tps
cp /usr/local/share/tps/tps-bindings.conf ~/.config/tps/bindings
```

Then add this line to `~/.tmux.conf` and reload it:

```tmux
source-file ~/.config/tps/bindings
```

See [Bindings](bindings.md) for what each key does.

## Check the install

```sh
tps --version
tps --help
```

`tps --help` prints the commands and the exit codes. `tps <command> --help` prints the help of one command. If the shell cannot find `tps`, the directory is not on your `PATH`.

## The documentation

The book you read now is an mdbook. Build it with:

```sh
make book             # build the HTML in doc/book/
make book-serve       # serve it on http://localhost:3000
make book-open        # open the built book in a browser
make book-clean       # remove doc/book/
```

These targets call `mdbook`, so install it first. One way:

```sh
cargo install mdbook
```

If `mdbook` is not installed, the targets print a short message and exit 3.
