#!/bin/sh
# Claude Code hook: when the session moves to another folder (into a git
# worktree, say), tell the Neovim folder views so the one beside it follows.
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
command -v nvim >/dev/null 2>&1 || exit 0

# Only the session the person is working in is followed. One started from
# inside another (a script the agent runs that calls `claude -p`) inherits the
# pane's name and would drag the folder view off to wherever it happens to
# start. It shows as a second `claude` among this script's parents.
sessions=0
parent=$PPID
while [ "${parent:-0}" -gt 1 ]; do
  # shellcheck disable=SC2046
  set -- $(ps -o ppid=,comm= -p "$parent" 2>/dev/null)
  [ "${2##*/}" = claude ] && sessions=$((sessions + 1))
  parent=$1
done
[ "$sessions" -le 1 ] || exit 0

# One line, with ' doubled, so it can stand inside a Vim string.
event=$(tr -d '\n' | sed "s/'/''/g")

asked=""
for address in "${XDG_STATE_HOME:-$HOME/.local/state}"/nvim/folder-view-*.sock; do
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
