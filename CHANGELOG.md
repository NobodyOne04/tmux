# Changelog

## Unreleased

### Changed
- Saved sessions keep program names, not their arguments (passwords ended up on disk), and only you can read them. After a reboot `nvim` opens empty, and `uv run`, `go run` and `ssh` with options leave a shell in their folder (ADR 0008)
- `tms` also lists `~/.local/src`, where zsh, tmux and nvim live on Linux (archminimal-setup ADR-0014)
- Plugins live in `/opt/archminimal/plugins/tmux` (`$ARCHMINIMAL_PLUGINS/tmux`), outside home; machines without `/opt/archminimal` keep `~/.local/share/tmux/plugins`

### Added
- ADRs in `docs/adr/`: the decisions behind the config, recorded retroactively
- `CLAUDE.md`: how to work on this repo with Claude Code
- CI runs `make check` on every PR, in an Arch container (current tmux; Ubuntu's 3.4 can't load the config)

### Fixed
- `tms`: Ctrl-X kills the selected session (it did nothing), and does nothing on a folder
- `tms`: two folders with the same name get their own sessions (`shared`, `two_shared`) instead of sharing the first one's
- `tms`: session names with spaces are listed whole, and a folder with `#` in its name opens (tmux read `#(…)` as a command)
- Status bar: the branch shows in folders with an apostrophe, and a folder's name can't run as a command
- Reloading the config no longer adds the terminal features again each time
- `make test`: regression tests for the above, part of `make check`
- `tms` also lists the repos in `/opt/archminimal` on archminimal machines, as archminimal-setup ADR-0007 says (Codex audit)
- Plugins (resurrect, continuum, extrakto) were never installed or loaded: tpm reads the plugin list from
  the text of `tmux.conf` and couldn't follow `source-file -F`. The list now lives in `tmux.conf`, and missing
  plugins are installed on every start (in the background), not only when tpm itself is missing
- README and `make deps` said tmux 3.4+; the config needs 3.5+ (`extended-keys-format`)

### Changed
- ADRs 0001-0007 accepted
- Saved sessions no longer include the text on screen (`@resurrect-capture-pane-contents off`): it would put
  printed secrets on disk, unencrypted, every 15 min
