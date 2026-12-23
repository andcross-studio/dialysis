# Changes

## 0.2.0

- **With `--json`, warnings are in the report,** as `warnings`. Before, they were printed after it as plain text, which broke whatever read the output. If you looked for those lines, look in the report now.
- **A rule that looks where there is no code stops the run,** if you list the places your rules look in under `places`. For code that is still to come, say so in `yet`, with what it waits for.
- **A `home` or a `skip` with no code in it is noted** at the end of a run. The status doesn't change.
- **`reached` goes through a type only from code that may make one.** Code that only named a struct used to be told off for what the struct's fields begin with.
- **For your own rules:** `c.file(name)` says which file a definition is in, and `quoted(source)` gives the strings written in it.

## 0.1.1

- **Packages you fetched are no longer judged** as if they were your code.
- **Code inside `${..}` in a string is read,** and a string that holds `$$`, a raw string or a byte string no longer hides what follows it.
- **`makes` tells you when something may be made** by `.{ .. }` or `Self { .. }`, which don't say what they make.
- **A name, a pattern or a root that isn't there stops the run** with status 2. Before, it found nothing and said nothing.
- **Files that Blood doesn't count in the workspace are named** at the end of a run, as no rule has judged them.
- **A folder called `std` is refused,** as that is what Blood calls its own library.

## 0.1.0

- The first version.
