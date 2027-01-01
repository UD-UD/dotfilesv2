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

[ -n "$REX_BLOCK" ] && command -v rex >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || exit 1

verb=$1
thread=$2
[ -n "$thread" ] || exit 1

# One Amp window for each Claude Code pane: its pane, then the thread it shows.
notes="${XDG_STATE_HOME:-$HOME/.local/state}/claude-code"
note="$notes/amp-window-${REX_BLOCK#block:}"
pane=""
shown=""
[ -f "$note" ] && read -r pane shown <"$note"

# A pane is gone once it is closed or Amp in it has ended.
there() { [ -n "$1" ] && rex block inspect "$1" >/dev/null 2>&1; }

# The bottom edge of Amp's input box. It is a plain line while Amp waits for
# input and says what Amp is doing otherwise ("╰ ∼ Streaming ──").
edge() { rex capture -b "$pane" --trim 2>/dev/null | tail -n 1; }

# Is there text in the input box, the lines right above that edge?
draft() {
  rex capture -b "$pane" --trim 2>/dev/null | awk '
    { line[NR] = $0 }
    END {
      for (i = NR - 1; i > 0 && index(line[i], "│") == 1; i--) {
        gsub(/│/, "", line[i])
        if (line[i] ~ /[^ ]/) exit 0
      }
      exit 1
    }'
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

# Opens the pane, without taking the keyboard, and notes it.
opened=""
open_pane() { # folder command...
  folder=$1
  shift
  opened=yes
  pane=$(rex split -b "$REX_BLOCK" --focus=false --ratio 50 --cwd "$folder" \
    --label "amp review" --json -- "$@" 2>/dev/null | jq -r '.block_ids[0] // empty')
  [ -n "$pane" ] && mkdir -p "$notes" && printf '%s %s\n' "$pane" "$thread" >"$note" || return 1
  for old in "$notes"/amp-window-*; do
    read -r owned _ <"$old" 2>/dev/null || continue
    there "$owned" || rm -f "$old"
  done
}

# Gives up on the request. A pane opened for it goes too: an Amp left there would
# keep the thread to itself, and the plugin could not go on in it out of sight.
give_up() {
  [ -n "$opened" ] && [ -n "$pane" ] && rex block close "$pane" >/dev/null 2>&1 && rm -f "$note"
  exit 1
}

# Waits until Amp can be typed into. A turn the person started, or a line they
# are typing, gets some time to end; after that the request joins it.
ready() {
  tries=0
  while [ $tries -lt 20 ]; do
    there "$pane" || return 1
    case "$(edge)" in "╰─"*) draft || return 0 ;; esac
    tries=$((tries + 1))
    sleep 1
  done
  case "$(edge)" in
    *Connecting* | *Loading*) return 1 ;;
    "╰"*) return 0 ;;
    *) return 1 ;; # a question, or a screen this script does not know
  esac
}

case "$verb" in
  look)
    [ "$shown" = "$thread" ] && there "$pane" || exit 1
    case "$(edge)" in "╰─"*) exit 3 ;; esac
    exit 0
    ;;

  stop)
    [ "$shown" = "$thread" ] && there "$pane" || exit 1
    case "$(edge)" in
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

    if ! there "$pane"; then
      open_pane "$where" "$@" || give_up
    elif [ "$shown" != "$thread" ]; then
      # never two at once: the one that is not noted would keep its thread for good
      rex block close "$pane" >/dev/null 2>&1
      there "$pane" && exit 1
      open_pane "$where" "$@" || give_up
    fi

    ready || give_up
    draft && line=" $line"
    rex send -b "$pane" "$line" && sleep 0.5 && rex send-key -b "$pane" enter || give_up
    ;;

  *) exit 1 ;;
esac
