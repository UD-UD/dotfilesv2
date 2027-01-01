#!/bin/sh
# Amp's own window beside Claude Code, in Rex. The se plugin has Amp review
# code; with this script it does so in a pane that can be watched and typed
# into, not out of sight. The plugin finds the script by SE_CONSULT_WINDOW
# (home/.zshenv.sh) and calls it in one of three ways:
#
#   ask <thread> <folder> <line> <command...>
#       show the Amp thread, by running the command in the folder unless it is
#       shown already, then type the line into it and press Enter
#   look <thread>     is it shown, and is Amp at work in it?
#   stop <thread>     interrupt what Amp is doing in it
#
# Exit 0 means done; for look, shown and at work (or in doubt). Exit 3 from
# look means shown, with Amp waiting for input. On anything else the plugin
# goes on without the window, so a step that is in doubt fails here.
#
# The first pane opens to the right of Claude Code. A thread that needs another
# one while that is in use gets it below the first. A pane nobody is using is
# taken for the next thread, so that they do not pile up.

[ -n "$REX_BLOCK" ] && command -v rex >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || exit 1

verb=$1
thread=$2
[ -n "$thread" ] || exit 1

# The Amp panes of this Claude Code pane, one on each line, the first on top:
# the pane, the thread it shows and the process of the review that asked last.
notes="${XDG_STATE_HOME:-$HOME/.local/state}/claude-code"
note="$notes/amp-window-${REX_BLOCK#block:}"
lock="$notes/amp-lock-${REX_BLOCK#block:}"
next_note="$notes/amp-next-${REX_BLOCK#block:}"

# A pane is gone once it is closed or Amp in it has ended.
there() { [ -n "$1" ] && rex block inspect "$1" >/dev/null 2>&1 </dev/null; }

# Does Rex say so itself? Before a note is dropped, no answer is not enough.
gone() {
  rex block inspect "$1" >/dev/null 2>&1 </dev/null
  [ $? -eq 3 ]
}

# The pane that shows the thread.
pane_of() {
  found=$(awk -v thread="$1" '$2 == thread { print $1; exit }' "$note" 2>/dev/null)
  there "$found" && echo "$found"
}

# The bottom edge of Amp's input box. It is a plain line while Amp waits for
# input and says what Amp is doing otherwise ("╰ ∼ Streaming ──").
edge() { rex capture -b "$1" --trim 2>/dev/null </dev/null | tail -n 1; }

# Is there text in the input box, the lines right above that edge?
draft() {
  rex capture -b "$1" --trim 2>/dev/null </dev/null | awk '
    { line[NR] = $0 }
    END {
      for (i = NR - 1; i > 0 && index(line[i], "│") == 1; i--) {
        gsub(/│/, "", line[i])
        if (line[i] ~ /[^ ]/) exit 0
      }
      exit 1
    }'
}

# Is Amp in the pane waiting, with nothing typed?
idle() {
  case "$(edge "$1")" in "╰─"*) ! draft "$1" ;; *) return 1 ;; esac
}

# Is the pane neither needed by a review nor used by the person?
free() { # pane process
  [ -n "$2" ] && kill -0 "$2" 2>/dev/null && return 1
  idle "$1"
}

# A session started from inside another one (a script the agent runs that calls
# `claude -p`) inherits the pane's name and would take the window over. It
# shows as a second `claude` among this script's parents.
nested() {
  sessions=0
  parent=$PPID
  while [ "${parent:-0}" -gt 1 ]; do
    # shellcheck disable=SC2046
    set -- $(ps -o ppid=,comm= -p "$parent" 2>/dev/null)
    [ "${2##*/}" = claude ] && sessions=$((sessions + 1))
    parent=$1
  done
  [ "$sessions" -gt 1 ]
}

# Two reviews can ask at the same moment: they choose their panes in turn. The
# lock is a link that names the process holding it.
take_turn() {
  mkdir -p "$notes" || return 1
  tries=0
  until ln -s "$$" "$lock" 2>/dev/null; do
    tries=$((tries + 1))
    [ $tries -gt 100 ] && return 1
    holder=$(readlink "$lock") && ! kill -0 "$holder" 2>/dev/null && rm -f "$lock"
    sleep 0.2
  done
  trap 'rm -f "$lock"' EXIT
}
end_turn() {
  rm -f "$lock"
  trap - EXIT
}

# Notes the thread's pane, in its old place or as the last one, and drops the
# panes that are gone.
note_down() { # pane
  touch "$note" && {
    known=""
    while read -r a_pane a_thread a_process; do
      if [ "$a_pane" = "$1" ]; then
        known=yes
        echo "$1 $thread $PPID"
      elif ! gone "$a_pane"; then
        echo "$a_pane $a_thread $a_process"
      fi
    done <"$note"
    [ -n "$known" ] || echo "$1 $thread $PPID"
  } >"$next_note" && mv "$next_note" "$note"
}

# Opens a pane for the thread, without taking the keyboard: in the place of one
# that is free, else below the first one, else beside Claude Code.
opened=""
open_pane() { # folder command...
  folder=$1
  shift
  first=""
  closed=""
  [ -f "$note" ] && while read -r a_pane a_thread a_process; do
    there "$a_pane" || continue
    if [ -z "$closed" ] && free "$a_pane" "$a_process"; then
      rex block close "$a_pane" >/dev/null 2>&1 </dev/null
      closed=yes
      there "$a_pane" || continue
    fi
    first=${first:-$a_pane}
  done <"$note"
  side=below
  [ -n "$first" ] || side=right
  pane=$(rex split -b "${first:-$REX_BLOCK}" --split="$side" --focus=false --ratio 50 \
    --cwd "$folder" --label "amp review" --json -- "$@" 2>/dev/null | jq -r '.block_ids[0] // empty')
  opened=$pane
  [ -n "$pane" ] || return 1
  for old in "$notes"/amp-window-*; do # those of Claude Code panes that are gone
    gone "block:${old##*/amp-window-}" && rm -f "$old"
  done
  return 0
}

# Gives up on the request. A pane opened for it goes too: an Amp left there would
# keep the thread to itself, and the plugin could not go on in it out of sight.
give_up() {
  [ -n "$opened" ] && rex block close "$opened" >/dev/null 2>&1
  exit 1
}

# Waits until Amp can be typed into. A turn the person started, or a line they
# are typing, gets some time to end; after that the request joins it.
ready() {
  tries=0
  while [ $tries -lt 20 ]; do
    there "$pane" || return 1
    idle "$pane" && return 0
    tries=$((tries + 1))
    sleep 1
  done
  case "$(edge "$pane")" in
    *Connecting* | *Loading*) return 1 ;;
    "╰"*) return 0 ;;
    *) return 1 ;; # a question, or a screen this script does not know
  esac
}

case "$verb" in
  look)
    pane=$(pane_of "$thread") || exit 1
    case "$(edge "$pane")" in "╰─"*) exit 3 ;; esac
    exit 0
    ;;

  stop)
    pane=$(pane_of "$thread") || exit 1
    case "$(edge "$pane")" in
      "╰─"*) exit 0 ;; # nothing is running
      "╰"*) rex send-key -b "$pane" escape && sleep 0.5 && rex send-key -b "$pane" escape ;;
      *) exit 1 ;;
    esac
    ;;

  ask)
    [ $# -ge 5 ] || exit 1
    nested && exit 1
    where=$3
    line=$4
    shift 4

    take_turn || exit 1
    pane=$(pane_of "$thread") || open_pane "$where" "$@" || give_up
    note_down "$pane" || give_up
    end_turn

    ready || give_up
    draft "$pane" && line=" $line"
    rex send -b "$pane" "$line" && sleep 0.5 && rex send-key -b "$pane" enter || give_up
    ;;

  *) exit 1 ;;
esac
