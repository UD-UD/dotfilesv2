#!/bin/sh
# Claude Code hook: when the session moves to another folder (into a git
# worktree, say), tell the Neovim folder views so the one beside it follows,
# and note the folder for Rex's floating panes.
#
# Claude Code hands the hook a line of JSON on stdin that holds the folder the
# session is now in. It is passed on as it is to every Neovim that listens (see
# "Following an agent into a worktree" in home/.config/nvim/init.lua), with the
# name of the Rex pane this session runs in. Each Neovim decides for itself:
# only one in the same Rex tab moves. Outside Rex nothing can sit beside the
# session, so there is nothing to do.
#
# Switched on in ~/.claude/settings.json; the README shows the lines.

[ -n "$REX_BLOCK" ] || exit 0
state="${XDG_STATE_HOME:-$HOME/.local/state}"

# Only the session the person is working in is followed. One started from
# inside another (a script the agent runs that calls `claude -p`) inherits the
# pane's name and would drag the folder view off to wherever it happens to
# start. It shows as a second `claude` among this script's parents.
sessions=0
agent=""
parent=$PPID
while [ "${parent:-0}" -gt 1 ]; do
  # shellcheck disable=SC2046
  set -- $(ps -o ppid=,comm= -p "$parent" 2>/dev/null)
  if [ "${2##*/}" = claude ]; then
    sessions=$((sessions + 1))
    agent=$parent
  fi
  parent=$1
done
[ "$sessions" -le 1 ] || exit 0

raw=$(cat)

# Claude Code itself never leaves the folder it was started in, so Rex, asked
# where this pane is, names that folder however far the session has moved. The
# floating panes (home/.config/rex/init.lua) read the real one from here: the
# process it belongs to, then the folder. Notes of sessions that have ended go.
if [ -n "$agent" ] && command -v jq >/dev/null 2>&1; then
  folder=$(printf '%s' "$raw" | jq -r '.new_cwd // .cwd // empty' 2>/dev/null)
  if [ -n "$folder" ] && mkdir -p "$state/claude-code"; then
    printf '%s\n%s\n' "$agent" "$folder" >"$state/claude-code/folder-${REX_BLOCK#block:}"
    for note in "$state"/claude-code/folder-*; do
      read -r owner <"$note" 2>/dev/null || continue
      kill -0 "$owner" 2>/dev/null || rm -f "$note"
    done
  fi
fi

command -v nvim >/dev/null 2>&1 || exit 0

# One line, with ' doubled, so it can stand inside a Vim string.
event=$(printf '%s' "$raw" | tr -d '\n' | sed "s/'/''/g")

asked=""
for address in "$state"/nvim/folder-view-*.sock; do
  [ -S "$address" ] || continue
  nvim --server "$address" \
    --remote-expr "luaeval('AgentMoved(_A[1], _A[2])', ['$event', '$REX_BLOCK'])" \
    >/dev/null 2>&1 &
  asked="$asked $!"
done

# A Neovim that is paused or waiting at a question never answers: give them a
# moment, then stop asking. The hook runs in the background, so nobody waits.
if [ -n "$asked" ]; then
  sleep 2
  # shellcheck disable=SC2086
  kill $asked 2>/dev/null
fi
exit 0
