#!/bin/bash
#
# Switches on "the folder view follows Claude Code" by adding three hook
# entries to Claude Code's own settings (~/.claude/settings.json). Each runs
# ~/.claude/follow-agent.sh, which etc/symlink_dotfiles.sh links from claude/.
#
# That settings file belongs to Claude Code and holds the person's permissions
# and plugins, so it is never linked or replaced: only the entries that are
# missing are added, after asking, and a copy of the file is kept beside it.
# Safe to run again; with nothing missing it changes nothing.
#

settings="$HOME/.claude/settings.json"
command_line='"$HOME"/.claude/follow-agent.sh 2>/dev/null || true'

say() { echo "  $1"; }

if [[ ! -d "$HOME/.claude" ]] || ! command -v claude &>/dev/null; then
  say "Claude Code is not set up on this machine: nothing to switch on."
  say "After installing it, run: $0"
  exit 0
fi

if [[ ! -e "$HOME/.claude/follow-agent.sh" ]]; then
  say "~/.claude/follow-agent.sh is not linked yet. Run etc/symlink_dotfiles.sh first."
  exit 0
fi

if ! command -v jq &>/dev/null; then
  say "This needs jq (brew install jq). Or add the entries by hand:"
  say "see \"Working beside Claude Code\" in the README."
  exit 0
fi

[[ -e "$settings" ]] || current='{}'
[[ -e "$settings" ]] && current="$(cat "$settings")"

# Which of the three are not there yet. An entry counts as present when any
# hook of that event already runs follow-agent.sh, however it is written.
missing="$(jq -r '
  def wired(event): any(.hooks[event][]?.hooks[]?; (.command // "") | contains("follow-agent.sh"));
  if type != "object" then error("not an object") else . end
  | . as $settings
  | [ "SessionStart", "CwdChanged", "PostToolUse" ] | map(select(. as $event | $settings | wired($event) | not)) | join(" ")
' <<< "$current" 2>/dev/null)" || {
  say "$settings is not something jq can read; left as it is."
  say "Add the entries by hand: see \"Working beside Claude Code\" in the README."
  exit 0
}

if [[ -z "$missing" ]]; then
  say "Already switched on."
  exit 0
fi

echo ""
say "In Rex, the Neovim folder view beside Claude Code can follow it into a"
say "git worktree. That needs these hook entries in $settings:"
say "  $missing"
say "Each runs ~/.claude/follow-agent.sh in the background. Nothing else in"
say "the file is touched."
echo ""

if [[ ! -t 0 ]]; then
  say "No terminal to ask on: not added. Run $0 to add them."
  exit 0
fi
read -r -p "  Add them? [Y/n] " answer || answer=n # no answer at all is a no
if [[ ! "${answer:-y}" =~ ^[Yy]$ ]]; then
  say "Left as it is."
  exit 0
fi

# Each missing entry is added as a group of its own, so the entries already
# there are not rearranged.
updated="$(jq --arg run "$command_line" --arg missing "$missing" '
  def entry: { type: "command", command: $run, async: true, timeout: 10 };
  ($missing | split(" ")) as $add
  | .hooks = (.hooks // {})
  | if $add | index("SessionStart") then .hooks.SessionStart = (.hooks.SessionStart // []) + [ { hooks: [ entry ] } ] else . end
  | if $add | index("CwdChanged") then .hooks.CwdChanged = (.hooks.CwdChanged // []) + [ { hooks: [ entry ] } ] else . end
  | if $add | index("PostToolUse") then
      .hooks.PostToolUse = (.hooks.PostToolUse // []) + [ { matcher: "EnterWorktree|ExitWorktree", hooks: [ entry ] } ]
    else . end
' <<< "$current" 2>/dev/null)"

# A broken settings file switches every setting in it off, so nothing is
# written unless the result reads back as an object that still has its keys.
if [[ -z "$updated" ]] || ! jq -e --argjson before "$current" \
  'type == "object" and (($before | keys) - keys | length == 0)' <<< "$updated" >/dev/null 2>&1; then
  say "Could not work out the change safely; $settings is left as it is."
  exit 0
fi

if [[ -e "$settings" ]]; then
  cp -p "$settings" "$settings.before-follow-agent"
  say "Copy of the file as it was: $settings.before-follow-agent"
fi
# Written through the existing file, so a link or its permissions stay.
printf '%s\n' "$updated" > "$settings"
say "Added: $missing"
