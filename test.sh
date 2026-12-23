#!/bin/sh
# Everything the README says Dialysis does, tried: the library's own tests, then the garden's rules from the outside.
set -eu
cd "$(dirname "$0")"
work=build/test; rm -rf "$work"; mkdir -p "$work"
blood check
(cd example/garden && blood check)
blood test
blood build rules.main -o garden-rules

garden=example/garden; list=example/rules/today.tsv; failed=0
# try NAME STATUS COMMAND…: runs it, keeps what it printed in $work/NAME, and holds it to that exit status
try() {
    name=$1; want=$2; shift 2; got=0
    "$@" >"$work/$name" 2>&1 || got=$?
    if [ "$got" = "$want" ]; then echo "ok: $name"; else failed=1; echo "FAILED: $name: status $got, not $want"; cat "$work/$name"; fi
}
says() { if ! grep -qF -- "$2" "$work/$1"; then failed=1; echo "FAILED: $1 doesn't say: $2"; cat "$work/$1"; fi; }
copy() { rm -rf "$work/garden"; cp -r "$garden" "$work/garden"; rm -rf "$work/garden/.blood"; cp "$list" "$work/today.tsv"; }

try clean 0 ./garden-rules $garden --today $list
says clean "ok: nothing new. 1 offence to go"
try prove 0 ./garden-rules $garden --prove $work/proof
says prove "3 rules and 0 refusals tried by their examples: 0 failed"
try owe 0 ./garden-rules $garden --owe page/page.blood
says owe "page/page.blood owes 1 of the 1 offence to go"

# the README's example: a page that asks for the time. What is printed is held to the letter
copy
(cd "$work" && sed 's#a/example/#a/#; s#b/example/#b/#' ../../example/break.patch | patch -s -p1)
try broken 1 ./garden-rules $work/garden --today $work/today.tsv
if ! diff example/broken.txt "$work/broken"; then failed=1; echo "FAILED: the broken garden isn't told as in example/broken.txt"; fi
try json 1 ./garden-rules $work/garden --today $work/today.tsv --json
says json '"rule":"clock"'

# a line added to the list by hand is refused, held against the list the branch came from
printf 'clock\tpage/page.blood\tgarden.page.is_dry\n' >>$work/today.tsv
try loosened 1 ./garden-rules $work/garden --today $work/today.tsv --head $list
says loosened "the list has an offence it hadn't: clock, page/page.blood:garden.page.is_dry. It only shrinks"

# mending the old offence takes it off the list
copy
sed -i.old 's/garden.theme.Ink { rgb: 0x1C4587 }/garden.theme.calm()/' $work/garden/page/page.blood && rm $work/garden/page/page.blood.old
try mended 0 ./garden-rules $work/garden --today $work/today.tsv --head $list
says mended "0 offences to go, 1 fewer than at the start (1)"
if grep -q title $work/today.tsv; then failed=1; echo "FAILED: the mended offence is still on the list"; fi

# renamed, it is told with --moved
copy
sed -i.old 's/pub fn title()/pub fn heading()/' $work/garden/page/page.blood && rm $work/garden/page/page.blood.old
sed -i.old 's/garden.page.title()/garden.page.heading()/' $work/garden/host/host.blood && rm $work/garden/host/host.blood.old
try renamed 1 ./garden-rules $work/garden --today $work/today.tsv --head $list
try moved 0 ./garden-rules $work/garden --today $work/today.tsv --head $list --moved colour page/page.blood:garden.page.title page/page.blood:garden.page.heading
try after-move 0 ./garden-rules $work/garden --today $work/today.tsv --head $list

# code that can't be read never passes
copy
echo 'pub fn broken( {' >>$work/garden/page/page.blood
try unreadable 2 ./garden-rules $work/garden --today $work/today.tsv

# ---------- what it could do to your files, held wrong. `kept` holds every file to what it was before

copy
sums() { (cd "$work" && find garden mine today.tsv -type f ! -path '*/.blood/*' -exec cksum {} + | sort -k3); }
kept() { sums >"$work/after"; if ! cmp -s "$work/before" "$work/after"; then failed=1; echo "FAILED: $1 changed files:"; diff "$work/before" "$work/after" || true; fi; }
mkdir -p "$work/mine/sub"; echo 'my own work' >"$work/mine/notes.blood"; echo 'pub fn mine() {}' >"$work/mine/sub/mine.blood"; echo 'my shopping' >"$work/mine/list.txt"
ln -s garden "$work/link"; sums >"$work/before"
g=$work/garden

# --prove empties its folder, so it takes only one that is new, empty or its own, and never the code, what holds it or what is in it
for to in $g $g/. $g/page $g/new $g/page/../new $work . / $work/link $work/link/page $work/mine $work/mine/sub $work/none/../garden/new; do
    try prove-refused 2 ./garden-rules $g --prove $to; kept "--prove $to"
    grep -qE 'Nothing was touched|say where that is' "$work/prove-refused" || { failed=1; echo "FAILED: --prove $to was refused for another reason:"; cat "$work/prove-refused"; }
done
try prove-file 2 ./garden-rules $g --prove $work/mine/list.txt; kept "--prove on a file"
[ ! -e $g/new ] && [ ! -e $work/none ] && [ ! -e $work/mine/.dialysis-scratch ] || { failed=1; echo "FAILED: a refused --prove left something behind"; }
says prove-file "Not a directory"
mkdir "$work/empty"
try prove-empty 0 ./garden-rules $g --prove $work/empty
try prove-again 0 ./garden-rules $g --prove $work/empty
try prove-new 0 ./garden-rules $g --prove $work/deep/new; kept "--prove in folders of its own"

# a list is written back shorter, so a file that isn't one is never taken for one, by any of them
try not-a-list 2 ./garden-rules $g --today $work/mine/notes.blood
try not-a-list-begin 2 ./garden-rules $g --today $work/mine/notes.blood --begin clock
try not-a-list-moved 2 ./garden-rules $g --today $work/mine/list.txt --moved colour a:b c:d; kept "--today on a file that isn't a list"
says not-a-list "isn't a list of offences, so it was left as it is"

# a newcomer's first list
try no-list 2 ./garden-rules $g --today $work/first.tsv
says no-list "To make one, say --today $work/first.tsv --begin RULE"
[ ! -e $work/first.tsv ] || { failed=1; echo "FAILED: a missing list was made without --begin"; }
for rule in clock colour layer; do try begin-$rule 0 ./garden-rules $g --today $work/first.tsv --begin $rule; done
cmp $work/first.tsv $list || { failed=1; echo "FAILED: the list begun afresh isn't the garden's"; }
try begun-twice 2 ./garden-rules $g --today $work/first.tsv --begin colour
try no-folder 2 ./garden-rules $g --today $work/nowhere/list.tsv --begin colour
says no-folder "$work/nowhere/list.tsv: No such file or directory"

# a word it doesn't know, or one that lacks its own, isn't passed over
try unknown 2 ./garden-rules $g --proof x
try lacking 2 ./garden-rules $g --prove
kept "a word it doesn't know"

[ $failed = 0 ] && echo "all is well" || exit 1
