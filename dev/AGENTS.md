# AGENTS.md

Guidance for AI coding agents working **on** the mirai package. mirai is
a minimalist async / parallel / distributed evaluation framework for R,
built on nanonext + NNG. R \>= 3.6, only runtime dependency is nanonext.

Claude Code users: add `.claude/CLAUDE.md` containing `@../AGENTS.md` to
import this file (`.claude/` is gitignored).

## Skill vs. this file

`inst/skills/r-mirai/SKILL.md` is LLM-targeted guidance for *writing
user code that calls mirai*. It ships in the package and to end users
via the `r-lib` plugin in
[posit-dev/skills](https://github.com/posit-dev/skills). When helping a
user *use* mirai, defer to the skill. **This file is for working on the
package source.**

## Commands

``` bash
NOT_CRAN=false Rscript -e 'testthat::test_local()'  # reduced development suite
NOT_CRAN=true Rscript -e 'testthat::test_local()'   # extended development suite
Rscript -e 'devtools::document()'                   # roxygen2 -> man/, NAMESPACE
Rscript dev/vignettes/precompile.R                  # rebuild pre-compiled vignettes
Rscript -e 'rmarkdown::render("README.Rmd")'        # rebuild README
```

``` bash
R CMD build --compact-vignettes=gs+qpdf .
env -u NOT_CRAN R CMD check --no-manual mirai_*.tar.gz
NOT_CRAN=true R CMD check --no-manual mirai_*.tar.gz
```

- Tests use sequential testthat 3e. `NOT_CRAN=true` gates extended tests
  (daemon connectivity, dispatcher).
- `test_local()` sets `NOT_CRAN=true` when the variable is unset. Set
  `NOT_CRAN=false` explicitly to verify the reduced suite through this
  entry point; the unset-variable `R CMD check` is the authoritative
  CRAN-like verification.

## Vignettes are pre-compiled

Vignettes need live daemon connections, so committed
`vignettes/v0X-*.Rmd` are *outputs*, not sources. To change a vignette:

1.  Edit `dev/vignettes/_v0X-*.Rmd`.
2.  `source("dev/vignettes/precompile.R")` — uses
    [`knitr::knit`](https://rdrr.io/pkg/knitr/man/knit.html) to write
    `vignettes/v0X-*.Rmd`.
3.  At install/check time, the declared `VignetteBuilder` is
    **litedown** (not knitr), which renders the already-knit `.Rmd`.

Never edit `vignettes/v0X-*.Rmd` directly.

## Formatter

Air, configured in `air.toml`: width 100, 2-space indent,
`persistent-line-breaks = false`. **`tests/` is excluded** — don’t
reformat the test files.

## Internal state (package-level envs in `R/mirai-package.R`)

These are dot-prefixed and inscrutable on first read:

- `.` — current compute profile, key `"cp"` (default `"default"`)
- `..` — compute profile configs (URLs, sockets, connection state)
- `.opts` —
  [`mirai_map()`](https://mirai.r-lib.org/dev/reference/mirai_map.md)
  collection options (`.flat`, `.progress`, `.stop`)
- `._` — error message templates, `hash = TRUE` for fast lookup
- `.command`, `.runner`, `.urlscheme`, `cli_enabled` — populated in
  `.onLoad`

`.onLoad` sets the URL scheme by platform: `abstract://` (Linux abstract
Unix sockets), `ipc:///tmp/` (macOS/POSIX Unix sockets), `ipc://`
(Windows named pipes). Override via `url` argument to
[`daemons()`](https://mirai.r-lib.org/dev/reference/daemons.md).

## Codebase shape (`R/`, 10 files)

Most filenames are self-explanatory. Non-obvious mappings:

- `parallel.R` —
  [`make_cluster()`](https://mirai.r-lib.org/dev/reference/make_cluster.md),
  the official alternative communications backend for R’s `parallel`
  package.
- `next.R` —
  [`nextstream()`](https://mirai.r-lib.org/dev/reference/nextstream.md)/[`nextget()`](https://mirai.r-lib.org/dev/reference/nextstream.md),
  the developer interface for packages extending mirai.
- The dispatcher itself is implemented in C **inside nanonext**; mirai
  only launches/queries it via `nanonext::.dispatcher_*`. (No NEWS
  entries needed for nanonext-internal additions.)

## Evaluation model (load-bearing when changing core)

mirai expressions evaluate in a **clean environment**, not the daemon’s
global env. Objects passed via `.args` populate that local env; objects
in `...` are assigned to the daemon’s global env (and persist across
subsequent calls on that daemon). There is **no closure capture from the
host** — every dependency must be passed explicitly.

`dispatcher = TRUE` (default): FIFO scheduling,
[`stop_mirai()`](https://mirai.r-lib.org/dev/reference/stop_mirai.md)
cancellation, custom serialization. `dispatcher = FALSE`: round-robin,
lower overhead, no cancellation/serialization.

## Error classes

- `miraiError` — wraps daemon errors; preserves `$stack.trace` and
  `$condition.class`.
- `miraiInterrupt` — task cancellation.

Both implement
[`conditionMessage()`](https://rdrr.io/r/base/conditions.html) /
[`conditionCall()`](https://rdrr.io/r/base/conditions.html).

## Packaging notes

- roxygen2 with markdown; `NAMESPACE` is generated — never hand-edit.
- Version is `major.minor.patch.dev` (current dev tag `.9000`).
- `AGENTS.md`, `.claude/`, and `.posit/` are in `.Rbuildignore` and
  don’t ship to CRAN.
- PR-comment commands (`.github/workflows/pr-commands.yaml`) —
  commenting `/document` runs `roxygen2::roxygenise()`; `/style` runs
  `styler::style_pkg()`. Both commit back to the PR branch.
