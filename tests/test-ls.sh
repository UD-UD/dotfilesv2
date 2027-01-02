#!/bin/zsh -f
# ls, l, ll, la and tree are typed by people and by agents: Claude Code runs its
# commands in a copy of this shell, without a terminal. Checks that both get a
# listing. A stand-in for eza says when it was used; like the real one, without a
# terminal and a folder to list, it reads names from its input.
#
#   ./tests/test-ls.sh

zmodload zsh/zpty || exit 1
start=${0:A:h}/../terminal/start.sh
work=$(mktemp -d) || exit 1
trap 'rm -r "$work"' EXIT
mkdir -p $work/bin $work/files/zfolder/inside
touch $work/files/.hidden
touch -t 202001010000 $work/files/a-old
touch -t 202101010000 $work/files/b-new
touch -t 202201010000 $work/files/zfolder

cat >$work/bin/eza <<'STANDIN'
#!/bin/sh
echo "eza $*"
[ -t 0 ] && exit
for word; do [ -e "$word" ] && exit; done
cat >/dev/null
STANDIN
chmod +x $work/bin/eza

pass=0 fail=0
check() { # what, wanted, got
  if [[ "$3" == "$2" ]]; then
    (( ++pass ))
  else
    (( ++fail ))
    print -r -- "not ok - $1"
    print -r -- "  want: $2"
    print -r -- "  got:  $3"
  fi
}

# The command is read after the settings are loaded, as in Claude Code.
with_eza=$work/bin:/usr/bin:/bin
shell=(/bin/zsh -f -c 'PATH=$1; cd $2; source $3; eval $4' - $with_eza $work/files $start)
one_line() { print -r -- ${(j: :)${(f)1}}; }

# No terminal, and an input that stays open and never says anything.
agent() {
  local out
  out=$(perl -e 'alarm 2; exec @ARGV' $shell $1 2>&1 < <(sleep 4))
  (( $? > 128 )) && out+=" HANGS"
  one_line "$out"
}

# At a terminal.
person() {
  local piece out
  zpty person ${(qq)shell} ${(qq)1}
  while zpty -r person piece; do out+=$piece; done
  zpty -d person
  one_line "${out//$'\r'/}"
}

plain() { one_line "$(cd $work/files && /bin/ls "$@")"; }

check "agent: ls lists the folder" "a-old b-new zfolder" "$(agent ls)"
check "agent: ls takes the options of the plain ls" "zfolder b-new a-old" "$(agent 'ls -t')"
check "agent: ls of a folder" "inside" "$(agent 'ls zfolder')"
check "agent: the typo of ls" "a-old b-new zfolder" "$(agent sl)"
check "agent: l" ".hidden a-old b-new zfolder" "$(agent l)"
check "agent: ll" "$(plain -lh)" "$(agent ll)"
check "agent: la" "$(plain -lhA)" "$(agent la)"
check "agent: tree takes the folder it is in" "eza --tree ." "$(agent tree)"
check "agent: tree with an option only" "eza --tree -L 1 ." "$(agent 'tree -L 1')"
check "agent: tree of a folder" "eza --tree zfolder -L 1" "$(agent 'tree zfolder -L 1')"
check "agent: an input that is empty is no reason to list nothing" "a-old b-new zfolder" "$(agent 'ls </dev/null')"

check "person: ls" "eza --group-directories-first" "$(person ls)"
check "person: ls with words" "eza --group-directories-first -a zfolder" "$(person 'ls -a zfolder')"
check "person: ls into a pipe" "eza --group-directories-first" "$(person 'ls | cat')"
check "person: l" "eza -1a" "$(person l)"
check "person: ll" "eza -lh --git" "$(person ll)"
check "person: la" "eza -lah --git" "$(person la)"
check "person: tree" "eza --tree" "$(person tree)"

shell[6]=/usr/bin:/bin # the PATH, without eza
check "without eza: ls" "a-old b-new zfolder" "$(agent ls)"
check "without eza: la" "$(plain -lhA)" "$(agent la)"

print "RESULT pass=$pass fail=$fail"
(( fail == 0 ))
