#!/usr/bin/env bash
# Regression tests on a throwaway tmux server: every tmux call below, tms's included, goes to it.
set -euo pipefail

repo=$(cd "$(dirname "$0")/.." && pwd)
real=$(command -v tmux)
tmp=$(mktemp -d)   # on its own line: if it fails, stop here, before the rm -rf below has a path
tmp=$(cd "$tmp" && pwd -P)
sock=tms-test-$$
trap '"$real" -L "$sock" kill-server 2>/dev/null || true; rm -rf "$tmp"' EXIT
unset TMUX TMUX_PANE

mkdir -p "$tmp/bin" "$tmp/one/shared/src" "$tmp/two/shared" "$tmp/p/a.b" "$tmp/p/a_b" "$tmp/p/a b" "$tmp/p/scratch" "$tmp/O'Brien x"
ln -s "$tmp/one/shared" "$tmp/alias"
# there is no client to switch: print where tms would have gone
cat > "$tmp/bin/tmux" <<EOF
#!/usr/bin/env bash
case \$1 in attach-session|switch-client) echo "\${3#=}"; exit ;; esac
exec "$real" -L "$sock" -f /dev/null "\$@"
EOF
chmod +x "$tmp/bin/tmux"
export PATH="$tmp/bin:$PATH" TMS_PROJECTS="$tmp/p" XDG_STATE_HOME="$tmp/state"

is() { [[ $2 == "$3" ]] || { printf 'FAIL %s\n  want: %s\n  got:  %s\n' "$1" "$3" "$2"; exit 1; }; }
tms() { bash "$repo/bin/tms" "$@"; }

# one session per folder
is 'first project'         "$(tms "$tmp/one/shared")" shared
is 'same name, other folder' "$(tms "$tmp/two/shared")" two_shared
is 'again'                 "$(tms "$tmp/two/shared")" two_shared
is 'through a symlink'     "$(tms "$tmp/alias")" shared
mkdir -p "$tmp/c1/App" "$tmp/c2/app"; tms "$tmp/c1/App" >/dev/null; tms "$tmp/c2/app" >/dev/null
is 'App next to app'       "$(tms "$tmp/c1/App")" App
tmux kill-session -t =App; tmux kill-session -t =app
is 'a.b'                   "$(tms "$tmp/p/a.b")" a_b
is 'a_b'                   "$(tms "$tmp/p/a_b")" p_a_b
third=$(tms "$tmp/p/a b"); [[ $third == *a_b* ]] || { echo "FAIL third folder: $third"; exit 1; }
# every name with parents taken too: the checksum one, and the same one next time
all=$(sed -n '/^names()/,/^}/p' "$repo/bin/tms"; echo 'names "$1"'); all=$(bash -c "$all" _ "$tmp/p/a b")
while IFS= read -r n; do tmux has-session -t "=$n" 2>/dev/null || tmux new-session -d -s "$n" -c /; done < <(sed '$d' <<<"$all")
tmux kill-session -t "=$third"; rm "$(grep -lx "$tmp/p/a b" "$tmp"/state/tms/*)"; tmux new-session -d -s "$third" -c /
last=$(tms "$tmp/p/a b"); [[ $last =~ ^a_b_[0-9]+$ ]] || { echo "FAIL checksum name: $last"; exit 1; }
is 'checksum name again'   "$(tms "$tmp/p/a b")" "$last"
is 'scratch is reserved'   "$(tms "$tmp/p/scratch")" p_scratch
tmux kill-session -t =shared
is 'keeps its session when the short name is free' "$(tms "$tmp/two/shared")" two_shared
# restored by resurrect: started in the folder the pane was in, here another project's
tmux new-session -d -s shared -c "$tmp/two"
is 'restored session'      "$(tms "$tmp/one/shared")" shared
mkdir -p "$tmp/w/app/app"; tmux new-session -d -s app -c "$tmp/w/app/app"; tmux new-session -d -s w_app -c "$tmp/w/app"
# not made by tms: known by the folder they started in
is 'one project inside another' "$(tms "$tmp/w/app")" w_app
mkdir -p "$tmp/v/lib/v_lib"; tmux new-session -d -s v_lib -c "$tmp/v/lib/v_lib"
is "not the inner project's session" "$(tms "$tmp/v/lib")" lib

# tmux runs #(…) in new-session's values: a folder's name must stay a name
evil="$tmp/#(touch pwned)"; mkdir "$evil"; name=$(tms "$evil"); sleep 0.5
is 'no command from a folder name' "$(find "$tmp" "$repo" "$HOME" -maxdepth 1 -name pwned 2>/dev/null)" ''
is 'folder with a #'       "$name|$(tmux display-message -p -t "=$name:" '#{session_path}')" "_(touch_pwned)|$evil"

# names with spaces are listed whole, scratch is hidden
tmux new-session -d -s demo; tmux new-session -d -s 'demo team'; tmux new-session -d -s scratch
list=$(tms --list | grep '^●' | cut -f2 | sort)
is 'list' "$(grep -E 'demo|^scratch$' <<<"$list")" $'demo\ndemo team'

# the picker's ctrl-x: only the selected session, never on a folder row (CI has no fzf)
if command -v fzf >/dev/null; then
  screen() { tmux capture-pane -p -t =picker:; }
  waitfor() { local i; for i in $(seq 50); do screen | grep -q "$1" && return; sleep 0.1; done; echo "FAIL picker: no '$1'"; screen; exit 1; }
  sessions() { tmux list-sessions -F '#{session_name}' | sort; }
  for sh in /bin/sh "$(command -v zsh || command -v bash)"; do
    tmux has-session -t '=demo team' 2>/dev/null || tmux new-session -d -s 'demo team'
    tmux new-session -d -s picker -x 160 -y 40 "$(printf 'env SHELL=%q PATH=%q TMS_PROJECTS=%q HOME=%q bash %q' "$sh" "$PATH" "$tmp/p" "$tmp" "$repo/bin/tms")"
    waitfor 'session ›'
    tmux send-keys -t =picker: -l 'demoteam'; waitfor '^▍.*demo team'
    before=$(sessions); tmux send-keys -t =picker: C-x
    for _ in $(seq 50); do tmux has-session -t '=demo team' 2>/dev/null || break; sleep 0.1; done
    is "ctrl-x on a session ($sh)" "$(sessions)" "$(grep -vx 'demo team' <<<"$before")"
    tmux send-keys -t =picker: C-u; tmux send-keys -t =picker: -l '/p/a_b'; waitfor '^▍.*/p/a_b'
    before=$(sessions); tmux send-keys -t =picker: C-x; sleep 0.5
    is "ctrl-x on a folder ($sh)" "$(sessions)" "$before"
    # two names that differ by a space: each ctrl-x kills its own row, so two of them clear both
    tmux new-session -d -s solo; tmux new-session -d -s 'solo '
    tmux send-keys -t =picker: C-x; sleep 0.5   # on the folder: only reloads the list
    tmux send-keys -t =picker: C-u; tmux send-keys -t =picker: -l solo; waitfor '^▍.*solo'
    for want in 1 0; do
      tmux send-keys -t =picker: C-x
      for _ in $(seq 30); do [[ $(sessions | grep -c solo) == "$want" ]] && break; sleep 0.1; done; sleep 0.3
      is "ctrl-x on names with an end space ($sh)" "$(sessions | grep -c solo)" "$want"
    done
    tmux kill-session -t =picker
  done
fi

# reloading the config doesn't pile up terminal features
load() { TMUX_CONFIG_CHECK=1 tmux source-file "$repo/tmux.conf"; tmux show-options -s terminal-features; }
tmux set-environment -g TMUX_CONFIG_CHECK 1
once=$(load); load >/dev/null
is 'three loads' "$(load)" "$once"
grep -q 'extkeys' <<<"$once" && grep -q '^terminal-features\[0\]' <<<"$once" || { echo "FAIL terminal-features: $once"; exit 1; }

# the status bar's branch command survives any folder name
git -C "$tmp/O'Brien x" init -q -b branch-ok 2>/dev/null
tmux new-session -d -s quote -c "$tmp/O'Brien x" 'sleep 60'
job=$(sed -n 's/.*#(\(git -C .* branch --show-current\).*/\1/p' "$repo/conf/theme.conf")
for _ in $(seq 20); do [[ $(tmux display-message -p -t =quote: '#{pane_current_path}') == *Brien* ]] && break; sleep 0.1; done
is 'branch in a quoted folder' "$(sh -c "$(tmux display-message -p -t =quote: "$job")")" branch-ok
echo 'ok: tms and config tests'
