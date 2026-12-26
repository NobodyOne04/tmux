#!/bin/sh
# save-command.sh <pane pid>: what a session snapshot may keep of the program in a pane (ADR 0008).
# Never its arguments, except in the exact forms below: they can hold passwords.
# Run by tmux-resurrect through @resurrect-save-command-strategy, see save-sessions.sh.
[ -n "${1:-}" ] || exit 0
# "+": in the foreground, so not the prompt's helpers; several (a pipe): nothing
ps -axww -o ppid=,stat=,args= | awk -v pid="$1" '
  $1 == pid && $2 ~ /\+/ {
    n++; prog = $3; sub(/.*\//, "", prog)
    if (prog ~ /^(lazygit|btop|k9s|top|htop|nvim|vim|vi|emacs)$/) out = prog
    else if (NF == 4 && prog == "ssh" && $4 ~ /^[A-Za-z0-9._@][A-Za-z0-9._@-]*$/) out = prog " " $4
    else if (NF == 4 && prog == "make" && $4 == "run-server") out = prog " " $4
  }
  END { if (n == 1 && out != "") print out }'
