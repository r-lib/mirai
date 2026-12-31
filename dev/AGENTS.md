# AGENTS.md

Use these instructions for changes to the mirai package source. For code
that uses mirai, use `inst/skills/r-mirai/SKILL.md`.

Support R \>= 3.6. Keep nanonext as the only runtime dependency.

## Commands

``` bash
NOT_CRAN=false Rscript -e 'testthat::test_local()'  # reduced suite
NOT_CRAN=true Rscript -e 'testthat::test_local()'   # extended suite
Rscript -e 'devtools::document()'                   # regenerate man/ and NAMESPACE
Rscript -e 'rmarkdown::render("README.Rmd")'        # rebuild README

R CMD build --compact-vignettes=gs+qpdf .
env -u NOT_CRAN R CMD check --no-manual mirai_*.tar.gz
NOT_CRAN=true R CMD check --no-manual mirai_*.tar.gz
```

Tests use sequential testthat 3e. If `NOT_CRAN` is unset, `test_local()`
sets it to `true`. For the authoritative CRAN-like check, use the
command with `env -u NOT_CRAN`.

## Generated files and formatting

- Use roxygen2 with Markdown. Never edit `NAMESPACE` directly.
- Format R code with Air. The `air.toml` configuration sets a 100-column
  width, 2-space indentation, and `persistent-line-breaks = false`.

### Vignettes

Edit `dev/vignettes/_v0X-*.Rmd`. Then run
`Rscript dev/vignettes/precompile.R`. Never edit the generated
`vignettes/v0X-*.Rmd` files.

The litedown vignette builder renders the generated files during
installation and checks.

## Source map

- `R/parallel.R` —
  [`make_cluster()`](https://mirai.r-lib.org/dev/reference/make_cluster.md),
  the alternative communications backend for the `parallel` package.
- `R/next.R` —
  [`nextstream()`](https://mirai.r-lib.org/dev/reference/nextstream.md)
  and
  [`nextget()`](https://mirai.r-lib.org/dev/reference/nextstream.md),
  the developer interface for packages that extend mirai.
- nanonext implements the dispatcher in C. mirai launches and queries it
  through `nanonext::.dispatcher_*`. Do not add NEWS entries for changes
  internal to nanonext.

Package-level environments in `R/mirai-package.R`:

- `.` — current compute profile, key `"cp"` (default `"default"`).
- `..` — compute profile configurations (URLs, sockets, connection
  state).
- `.opts` —
  [`mirai_map()`](https://mirai.r-lib.org/dev/reference/mirai_map.md)
  collection options (`.flat`, `.progress`, `.stop`).
- `._` — error message templates, with `hash = TRUE` for fast lookup.
- `.command`, `.runner`, `.urlscheme`, `cli_enabled` — populated by
  `.onLoad`.

`.onLoad` selects the URL scheme by platform: `abstract://` (Linux
abstract Unix sockets), `ipc:///tmp/` (macOS/POSIX Unix sockets), or
`winpipe://` (Windows named pipes). The `url` argument to
[`daemons()`](https://mirai.r-lib.org/dev/reference/daemons.md)
overrides this scheme.

## Core contracts

mirai expressions evaluate in a clean environment, not the daemon global
environment. Objects in `.args` populate the local environment. Objects
in `...` go to the daemon global environment and persist across calls on
that daemon. mirai does not capture closures from the host. Pass every
dependency explicitly.

- `dispatcher = TRUE` uses FIFO scheduling and supports
  [`stop_mirai()`](https://mirai.r-lib.org/dev/reference/stop_mirai.md)
  cancellation and custom serialization.
- `dispatcher = FALSE` uses round-robin scheduling with lower overhead,
  but no cancellation or custom serialization.

## Error classes

- `miraiError` wraps daemon errors and preserves `$stack.trace` and
  `$condition.class`.
- `miraiInterrupt` indicates task cancellation.

Both classes implement
[`conditionMessage()`](https://rdrr.io/r/base/conditions.html) and
[`conditionCall()`](https://rdrr.io/r/base/conditions.html).
