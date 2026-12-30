#!/bin/sh
# Everything the README says Dialysis does, tried: the library's own tests, then the garden's rules from the outside.
set -eu
cd "$(dirname "$0")"
want=$(cat .blood-version); have=$(blood --version 2>/dev/null | awk 'NR == 1 { print $2 }')
[ "$have" = "$want" ] || { echo "test.sh: this needs Blood $want (https://github.com/anomalyco/blood/releases), and blood here is ${have:-missing}" >&2; exit 2; }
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

# ---------- what could pass in silence. Each case has a new folder of its own

fresh() { g=$work/$1; mkdir "$g"; cp -r $garden/package.blood $garden/theme $garden/page $garden/host "$g/"; cp "$list" "$work/$1.tsv"; }

# a colour made where it's easy to miss, each in a definition of its own
fresh hiding
cat >$g/page/hidden.blood <<'END'
namespace garden.page

pub struct Card { pub ink: garden.theme.Ink = garden.theme.Ink { rgb: 1 } }
pub const RED: garden.theme.Ink = garden.theme.Ink { rgb: 2 }
pub fn in_a_string() -> str { "a ${garden.theme.paint("x", garden.theme.Ink { rgb: 3 })} b" }
pub fn after_a_dollar() -> garden.theme.Ink {
    let _ = "$${"
    garden.theme.Ink { rgb: 4 }
}
pub fn unnamed() -> garden.theme.Ink { .{ rgb: 5 } }
END
try hidden 1 ./garden-rules $g --today $g.tsv
for name in Card RED in_a_string after_a_dollar; do says hidden "\`garden.page.$name\` makes a \`garden.theme.Ink\`"; done
says hidden "\`garden.page.unnamed\` may make a \`garden.theme.Ink\`"

# a folder called std, which Blood takes for its own
fresh own-std; mkdir $g/std
printf 'namespace garden.own\npub fn sly() -> garden.theme.Ink { garden.theme.Ink { rgb: 1 } }\n' >$g/std/own.blood
try std-folder 2 ./garden-rules $g --today $g.tsv
says std-folder "is in a folder called \`std\`"

# a file that isn't in the workspace is told of, as no rule sees it
fresh with-other; mkdir $g/other
printf 'Package { name: "other", src: "." }\n' >$g/other/package.blood
printf 'namespace other\npub fn far() -> u32 { 1 }\n' >$g/other/far.blood
try apart 0 ./garden-rules $g --today $g.tsv
says apart "note: not judged, as Blood doesn't count this file in the workspace: other/far.blood"

# rules that ask about what isn't there
fresh asked; n=0
for ask in 'c.names(d, ["std.perf.*"])' 'c.names(d, ["garden.gone"])' 'c.names(d, ["garden.gone.*"])' 'c.reached(d, ["*_gone"])'; do
    n=$((n + 1)); ws=$work/ws$n; mkdir -p $ws/rules $ws/dialysis
    cp code.blood read.blood rule.blood run.blood package.blood $ws/dialysis/
    ASK=$ask awk '/^fn no_clock/ { print "fn no_clock(c: dialysis.Code, d: dialysis.Def) -> Option<str> { " ENVIRON["ASK"] " }"; next } { print }' example/rules/rules.blood >$ws/rules/rules.blood
    printf 'Package { name: "rules", entry: "rules.main", deps: [Dep { name: "dialysis", caps: [.Fs, .Process, .Stdio] }] }\n' >$ws/rules/package.blood
    echo 'Workspace { members: ["dialysis", "rules"] }' >$ws/workspace.blood
    (cd $ws && blood build rules.main -o ../asking$n) >$work/asking-build 2>&1 || { failed=1; cat $work/asking-build; }
    try gone-$n 2 $work/asking$n $g --today $g.tsv
    says gone-$n "clock can't be judged: the rule asks"
done

# code that was fetched is not yours: it isn't judged, and a proof still finds it. Needs the network
fresh fetching
if (cd $g && blood pkg add csv) >$work/fetch 2>&1; then
    try fetched 0 ./garden-rules $g --today $g.tsv
    try fetched-prove 0 ./garden-rules $g --prove $work/fetched-proof
elif [ -n "${CI:-}" ]; then failed=1; cat $work/fetch
else echo "skipped: a fetched package, as Blood's csv couldn't be fetched"; fi

# places with no code in them. Each case is a set of rules of its own, over the same garden
fresh placed; n=0
for more in 'places: ["theme/", "nowhere/"]' 'places: ["nowhere/"], yet: [dialysis.Yet { place: "nowhere/", until: "it is built" }]' 'skip: ["nowhere/"]' 'places: ["theme/"], yet: [dialysis.Yet { place: "theme/", until: "it is built" }]'; do
    n=$((n + 1)); ws=$work/pl$n; mkdir -p $ws/rules $ws/dialysis
    cp code.blood read.blood rule.blood run.blood package.blood $ws/dialysis/
    MORE=$more awk '{ sub(/, places: dialysis.places_of\(LAYERS\)/, ""); sub(/outside: \["std.sys.\*"\]/, "outside: [\"std.sys.*\"], " ENVIRON["MORE"]); print }' example/rules/rules.blood >$ws/rules/rules.blood
    printf 'Package { name: "rules", entry: "rules.main", deps: [Dep { name: "dialysis", caps: [.Fs, .Process, .Stdio] }] }\n' >$ws/rules/package.blood
    echo 'Workspace { members: ["dialysis", "rules"] }' >$ws/workspace.blood
    (cd $ws && blood build rules.main -o ../placing$n) >$work/placing-build 2>&1 || { failed=1; cat $work/placing-build; }
done
try place-empty 2 $work/placing1 $g --today $g.tsv
says place-empty "there is no code at nowhere/, where the rules look"
try place-yet 0 $work/placing2 $g --today $g.tsv
says place-yet "note: no code yet at nowhere/ (until it is built)"
try skip-empty 0 $work/placing3 $g --today $g.tsv
says skip-empty "note: no code to judge at \`nowhere/\`, skipped"
try place-come 1 $work/placing4 $g --today $g.tsv
says place-come "warning: there is code at \`theme/\` now"
# warnings are in the report, and nothing is printed beside it
try place-json 1 $work/placing4 $g --today $g.tsv --json
says place-json '"warnings":["there is code at `theme/` now'
[ "$(wc -l <$work/place-json)" -eq 1 ] || { failed=1; echo "FAILED: something is printed beside the JSON"; cat $work/place-json; }

echo "--- how long the rules take, on $(uname -sm)"
time ./garden-rules $garden --today $list || failed=1
time ./garden-rules $garden --today $list || failed=1

[ $failed = 0 ] && echo "all is well" || exit 1
