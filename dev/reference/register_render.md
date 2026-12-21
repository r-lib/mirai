# Evaluate Rendered Code Chunks on Daemons

Registers mirai as the evaluation executor for chunk routing in knitr
and litedown documents (including R Markdown and Quarto). Chunks tagged
with a `compute` chunk option then evaluate on a mirai daemon instead of
in the host session. Use this to run selected chunks on parallel or
remote daemons.

## Usage

``` r
register_render()
```

## Value

Invisible NULL. Called for the side effect of registering the executor.

## Details

Before rendering, set up daemons for each compute profile with
[`daemons()`](https://mirai.r-lib.org/dev/reference/daemons.md). Then
call `register_render()` once, typically in a setup chunk. For each R
code chunk:

- `#| compute: gpu` evaluates the chunk on the `"gpu"` compute profile.

- `#| compute: true` evaluates the chunk on the `"default"` profile.

- An untagged chunk evaluates in the host session, unchanged.

Only `TRUE` and non-empty character profile names are valid non-`NULL`
`compute` values. Other values, including `FALSE`, error.

Registration sets `options(compute.executor = ...)`. The renderers
consult this option at each tagged chunk. No renderer package is
attached or modified. To unregister, set
`options(compute.executor = NULL)`.

Use a **single daemon with `cleanup = FALSE`** for each routing profile,
for example `daemons(1, .compute = "gpu", cleanup = FALSE)`. This
mirrors the usual rendering session: `cleanup = FALSE` preserves the
daemon's global environment between chunks, so objects created in one
chunk are visible in later chunks on the same profile. A single daemon
keeps those chunks in the same process. Chunks on different profiles,
and the host session, remain isolated from one another. Inline R code
always evaluates in the host session.

Each daemon of a routed profile needs the renderer package installed:
knitr for knitr documents, or litedown for litedown documents. Use the
same version as on the host. The executor checks the daemon for the
renderer package before evaluating each routed chunk, and fails with an
informative error if it is missing. For knitr chunks that plot, use the
same R version on host and daemon: recorded plots are not portable
across R or graphics engine versions.

You can call `register_render()` more than once. It warns if a different
executor is already registered. Each call resets the per-profile
single-daemon check, so it runs again on the next routed chunk (for
example after a mid-session `daemons(0)`).

## Examples

``` r
if (FALSE) { # interactive()
# in a setup chunk of a knitr / R Markdown / Quarto / litedown document:
library(mirai)
daemons(1, .compute = "gpu", cleanup = FALSE)
register_render()
}
```
