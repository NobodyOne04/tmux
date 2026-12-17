# Changelog

## Unreleased

### Changed
- `tms` also lists `~/.local/src`, where zsh, tmux and nvim live on Linux (archminimal-setup ADR-0014)
- Plugins live in `/opt/archminimal/plugins/tmux` (`$ARCHMINIMAL_PLUGINS/tmux`), outside home; machines without `/opt/archminimal` keep `~/.local/share/tmux/plugins`

### Added
- ADRs in `docs/adr/`: the decisions behind the config, recorded retroactively
- `CLAUDE.md`: how to work on this repo with Claude Code
- CI runs `make check` on every PR, in an Arch container (current tmux; Ubuntu's 3.4 can't load the config)

### Fixed
- `tms` also lists the repos in `/opt/archminimal` on archminimal machines, as archminimal-setup ADR-0007 says (Codex audit)
- Plugins (resurrect, continuum, extrakto) were never installed or loaded: tpm reads the plugin list from
  the text of `tmux.conf` and couldn't follow `source-file -F`. The list now lives in `tmux.conf`, and missing
  plugins are installed on every start (in the background), not only when tpm itself is missing
- README and `make deps` said tmux 3.4+; the config needs 3.5+ (`extended-keys-format`)

### Changed
- ADRs 0001-0007 accepted
- Saved sessions no longer include the text on screen (`@resurrect-capture-pane-contents off`): it would put
  printed secrets on disk, unencrypted, every 15 min
