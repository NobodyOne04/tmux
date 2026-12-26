#!/usr/bin/env bash
# save-sessions.sh [quiet]: save the tmux sessions, without the programs' arguments (ADR 0008).
# save-sessions.sh --setup: only prepare that (when the config loads).
# The one way to save: prefix C-s, the menu and continuum all come here. resurrect silently saves full
# command lines when it can't find save-command.sh, so no save starts before that is ruled out.
set -euo pipefail
umask 077

fail() { tmux display-message "sessions not saved: $1"; exit 0; }   # not 1: tmux would open a view with it

here=$(cd "$(dirname "$0")" && pwd)
plugin=${TMUX_PLUGIN_MANAGER_PATH:-}/tmux-resurrect
dir=$(tmux show-options -gqv @resurrect-dir)
[[ $dir == /* ]] || fail '@resurrect-dir is not set'
{ mkdir -p "$dir" && chmod 700 "$dir"; } 2>/dev/null || fail "cannot make $dir private"

# a copy: switching branches in this repo during a save must not make the script disappear
copy=$dir/save-command.sh
{ cp "$here/save-command.sh" "$copy.$$" && chmod 700 "$copy.$$" && mv -f "$copy.$$" "$copy" && "$copy"; } 2>/dev/null ||
  fail "cannot run $copy"
# resurrect takes a file name in its own folder, without .sh: climb to / first
strategy=../../../../../../../../../../../../../../../..${copy%.sh}
tmux set-option -g @resurrect-save-command-strategy "$strategy"
# (on the very first start the plugin isn't there yet)
[[ ! -d $plugin || -x $plugin/save_command_strategies/$strategy.sh ]] || fail 'tmux-resurrect cannot reach save-command.sh'
[[ ${1:-} != --setup ]] || exec tmux set-option -g @save-filter-ready 1
[[ -d $plugin ]] || fail 'tmux-resurrect is not installed'
exec "$plugin/scripts/save.sh" "$@"
