# Dialysis

[![BloodPkg](https://bloodpkg.org/badge/andcross-studio/dialysis.svg)](https://bloodpkg.org/pkg/andcross-studio/dialysis/)

Architecture rules for [Blood](https://blood-lang.org), written in Blood. You write down where things belong; when someone breaks it, they're told why it matters, what to write instead, and where that is
done well.

![Dialysis: architecture rules for the Blood programming language. A page asked the clock what day it is, and Dialysis answers with why that's wrong, how to fix it, and where it's done well.](art/dialysis.png)

```
$ ./garden-rules example/garden --today example/rules/today.tsv
page/page.blood:18: warning lint[clock] `garden.page.is_dry` names `std.sys.Clock`
  why: A test can't choose what day it is.
  fix: Take the day as an argument, `today: u64`.
  see: `list` in page/page.blood.

An old offence that only moved, or has a new name, is told with --moved RULE OLD_FILE:NAME NEW_FILE:NAME
1 new. 2 offences to go, 1 more than at the start (1): colour 1 of 1
```

That is what a page of a small app gets for asking the clock what day it is. The rule behind it:

```blood
fn no_clock(c: dialysis.Code, d: dialysis.Def) -> Option<str> { c.names(d, ["std.sys.Clock"]) }

dialysis.Rule {
    name: "clock", find: no_clock, home: "host/"
    why: "A test can't choose what day it is."
    fix: "Take the day as an argument, `today: u64`."
    see: "`list` in page/page.blood."
    // ... and one bad and one good example, which are the rule's tests
}
```

> **This is early, and so is Blood**, which is before its 1.0 and changes without warning. Dialysis reads the compiler's JSON, so a new Blood can break it. It is written for Blood 0.0.20, and to stop with an error
> when it can't read your code, but it can miss things: [what it doesn't do yet](#what-it-doesnt-do-yet) lists those we know.

## Try it

You need [Blood 0.0.20](https://github.com/anomalyco/blood#get-started) and Clang 16 or later.

```sh
git clone https://github.com/andcross-studio/dialysis && cd dialysis
blood build rules.main -o garden-rules
./garden-rules example/garden --today example/rules/today.tsv      # ok: nothing new

git apply example/break.patch                                      # a page asks for the time
./garden-rules example/garden --today example/rules/today.tsv      # the error above
git apply -R example/break.patch
```

[`example/garden`](example/garden) is the app and [`example/rules`](example/rules) holds its three rules: only the host reads the clock, only the theme makes a colour, and the theme never leans on a page.
`./test.sh` runs every test, and tries what this page says.

## Add it to your project

Your rules are a small program of their own, beside your code:

```sh
blood new rules && cd rules
blood pkg add github:andcross-studio/dialysis@v0.2.0 --caps Fs,Process,Stdio
curl -fsSL https://raw.githubusercontent.com/andcross-studio/dialysis/v0.2.0/example/rules/rules.blood > main.blood
```

Now change `main.blood`: put your own places and names where the garden's are. Then `blood build -o ../app-rules`, and `../app-rules DIR` judges the workspace in that folder. Dialysis reads your files, runs `blood` and
prints, so those are the three things you allow it.

**Look to the compiler first.** `caps: []`, a missing `needs`, a dependency you don't list and a `priv` field all refuse bad code with no rule at all. Write a rule only for what is left.

## What a rule can ask

Each answers with what is wrong, or `.None`:

| | |
|---|---|
| `c.names(d, names)` | this may only be named here. `"std.sys.*"` is all that begins so |
| `c.makes(d, "app.Ink")` | this may only be made here: a struct written out, whole or with `..old` |
| `c.reached(d, ["*_frame"])` | this may not reach that: the chain from the root to `d`, by who names whom. It goes through a type only from code that may make one |
| `c.grows(d)` | it adds to a list that no room was made for |
| `c.strays(d, layers)` | this layer may not use that one |
| `c.says(d, words)` | none of its own identifiers has this word in it |

A rule is an ordinary function, so it can also look at `d.kind`, `d.sig`, `d.source` and `d.uses` for itself, ask `c.file(name)` where a definition is, or read the strings in it with `dialysis.quoted(d.source)`.

- **`home`** is where the thing is allowed. A place counts at any depth, and by how it begins: `host/` is also `page/host/`, and `app/kit` is also `app/kitchen.blood`.
- **`bad` and `good`** are the rule's tests. `--prove` puts them into a copy of your own code: the first must be caught by this rule, and the second must pass them all.
- **Names from outside your code** go in the project's `outside`: Blood's own library, and any package you fetched. A star there, as in `std.sys.*`, takes in only the services and layers of Blood's library, so
  name its functions and types whole: `std.perf.now_ns`.
- **When `names`, `makes` or `reached` is asked about something that isn't there,** and the rule hands on that answer, the run ends with status 2 instead of quietly finding nothing.
- **Say where your rules look,** in the project's `places` (`places_of(LAYERS)` gives the layers'). If a place has no code in it, because it moved or was misspelt, the run ends with status 2, as the rules would find nothing there and seem to
  pass. For code that is still to come, say so in `yet`, with what it waits for. A `home` or a `skip` with nothing in it is only noted.
- **`Refusal`** puts your words beneath one of the compiler's own errors.

## Old code

You can bring a rule in while old code still breaks it. Its offences are listed in a file, those may stand, and nothing new may join them.

```
app-rules DIR [--today LIST] [--json]                      0 all is well, 1 something was found, 2 the code couldn't be judged
app-rules DIR --owe PLACE                                  all that one file or folder owes
app-rules DIR --prove SCRATCH                              try every rule's examples
app-rules DIR --today LIST --begin RULE                    list the offences of a rule that is new, once
app-rules DIR --today LIST --moved RULE OLD NEW            an offence was moved or renamed, each `file:name`
```

To begin a list, name a file that isn't there yet, once for each rule: `./app-rules app --today rules/today.tsv --begin layer`.

The list shortens itself as offences go. **To stop it growing by hand as well, hold it against the one your branch came from:**

```sh
git show "$(git merge-base HEAD origin/main)":rules/today.tsv > before.tsv
./app-rules app --today rules/today.tsv --head before.tsv
```

A line that wasn't there is refused, unless its rule is new or `--moved` put it in another's place. So begin every rule, even one with no offences. For the one place that may break a rule for good, there is
`Except`, which asks for a reason and tells you when it's no longer needed.

## What it does to your files

**It never writes to the code it judges.** (Blood itself keeps its cache there, in `.blood`.) It writes in two places only:

- **The list you name with `--today`,** which it shortens, and changes for `--begin` and `--moved`. A file that isn't a list of offences is refused and left as it is.
- **The folder you name with `--prove`,** whose `.blood` files and `package.lock` it deletes and writes as it likes. So it takes only a folder that is new, empty or made by it before, and never one that is, holds or lies inside your code.

`./test.sh` tries each of those with files that must survive.

## What it doesn't do yet

- **It doesn't point at the expression**, only at the definition it's in.
- **It sees who names a thing, not what runs.** A call through a function pointer or a closure isn't followed, and `reached` can show a chain that never runs. `names` looks at one definition: if a helper of yours reads
  the clock where that's allowed, whoever calls the helper passes.
- **`makes` finds a value written out,** never a field that is changed (`ink.rgb = 1`) or an enum's case. Where the code says only `.{ .. }` or `Self { .. }`, it says that it *may* make one, and it can miss one whose type
  the definition never names.
- **`grows` goes by a field's name,** so two fields of one name are taken together, and it can't see a list grown through a helper.
- **`says` finds parts of words:** "plant" is in "transplant".
- **It leaves tests out**, and every file that ends in `_tests.blood`. It doesn't judge packages you fetched.
- **A `.blood` file that Blood doesn't count in the workspace isn't judged.** Dialysis names such files at the end of a run (`unjudged` with `--json`), and the status stays 0.
- **With `--json`, an error is still plain text.**
- **It checks only the places you list.** It can't see where a rule's own function looks, layers included, unless they are in `places`.
- **The line it gives can be wrong** when the same text stands twice in a file.
- **The part that reads Blood's JSON, and the command itself, have no unit tests.** `./test.sh` tries them from the outside, on small made-up code.
- **It isn't in `blood lint`** or in your editor. It is a program you run, and it checks the whole workspace each time.
- **We've used it on one app so far.** Its tests pass on Linux (x86-64) and macOS (Apple silicon). It hasn't been tried on Windows.
- **It isn't instant.** The garden, three small files, takes 1.4 to 1.8 seconds on GitHub's Linux machines and 2.1 to 3 on its Macs; every run of this repository's tests prints that again. We have no figure for a large
  project yet.

It is a stopgap: when Blood takes a project's own rules, use those. What we would ask of Blood for that is a package of rules given what its own lint rules are given, `blood show --callees --json` with the site and
kind of each use, and an allowance for one definition with a reason.

## Beside other tools

Nothing here is a new idea on its own. [ArchUnit](https://www.archunit.org) for Java, [dependency-cruiser](https://github.com/sverweij/dependency-cruiser) for JavaScript and
[import-linter](https://github.com/seddonym/import-linter) for Python hold a design with rules in the same way, are far older, and can do much that this can't. The first two also keep a list of old
offences that can shrink. As far as we know, this is the first for Blood. What we haven't seen together elsewhere:

- every rule must carry a fix and a place where it's done well, beside its reason;
- its examples are tried inside a copy of your real code, not in a test bench of their own;
- the list of old offences is held against the branch you started from, so an edit by hand can't loosen it.

## How it works

It runs `blood check`, then reads `blood map`, `blood show` and `blood show --callers` as JSON: every definition, its source, and who names it, all resolved by the compiler, so `names`, `strays` and `reached` don't
depend on how a name is spelled. `makes`, `grows` and `says` also read the source's words. Code that doesn't check, JSON of another shape or a count that doesn't add up ends with status 2. The reading is all in `read.blood`, which is the one file to mend when Blood's JSON changes.

## Licence

[CC0 1.0](LICENSE): use it for anything. What came from where is in [LICENSES.md](LICENSES.md). Blood is made by [Anomaly](https://github.com/anomalyco/blood); this isn't part of it, or endorsed by them.
