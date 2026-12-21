# mirai - Evaluate Document Chunks on Daemons

### 1. Overview

When you render a knitr, R Markdown, Quarto, or litedown document,
[`register_render()`](https://mirai.r-lib.org/dev/reference/register_render.md)
lets you evaluate selected R chunks on a mirai daemon. Other chunks
continue to evaluate in the host session.

This is useful for chunks that need a GPU, more memory, or access to a
different machine.

Use the `compute` chunk option to choose where each chunk evaluates:

- `#| compute: gpu` evaluates the chunk on the `"gpu"` compute profile
- `#| compute: true` evaluates the chunk on the `"default"` profile
- an untagged chunk evaluates in the host session, unchanged

### 2. The setup chunk

In the document’s setup chunk, create one daemon for each compute
profile. Set `cleanup = FALSE` so objects remain available between
chunks. Then call
[`register_render()`](https://mirai.r-lib.org/dev/reference/register_render.md):

``` r

library(mirai)

daemons(1, cleanup = FALSE)
daemons(1, .compute = "gpu", cleanup = FALSE)

register_render()
```

[`register_render()`](https://mirai.r-lib.org/dev/reference/register_render.md)
sets `options(compute.executor = ...)`. The renderers use this option
for each tagged chunk.
[`register_render()`](https://mirai.r-lib.org/dev/reference/register_render.md)
does not attach or modify either renderer package. To unregister, set
`options(compute.executor = NULL)`.

With `cleanup = FALSE`, objects created in one chunk remain in the
daemon’s global environment and are available to later chunks on the
same profile. One daemon per profile keeps all chunks in the same
process.

For remote execution, pass `url` and `remote` to
[`daemons()`](https://mirai.r-lib.org/dev/reference/daemons.md), for
example
`daemons(1, url = host_url(), remote = remote_config(), .compute = "gpu", cleanup = FALSE)`.
Routed chunks then run on the remote machine, and figures are
transferred back to the host.

### 3. Tag chunks with `compute`

Add `#| compute: <profile>` to a chunk to evaluate it on a daemon. The
following chunk uses the `"gpu"` profile:

``` r

#| compute: gpu
Sys.getpid()
#> [1] 26720
```

An untagged chunk evaluates in the host session. The different process
IDs show where the chunks ran:

``` r

Sys.getpid()
#> [1] 26694
```

Routed chunks share state only with other chunks on the same profile.
They cannot access objects in the host session, and there is no closure
capture from the host. Objects created by a routed chunk are not visible
in the host session or on other profiles. Inline R code always evaluates
in the host session.

### 4. State persists between chunks on a profile

The second chunk uses the `model` object created by the first:

``` r

#| compute: gpu
model <- lm(Sepal.Length ~ Petal.Length, data = iris)
coef(model)
#>  (Intercept) Petal.Length 
#>    4.3066034    0.4089223
```

``` r

#| compute: gpu
summary(model)$r.squared
#> [1] 0.7599546
```

The host session and other profiles cannot access `model`:

``` r

exists("model")
#> [1] FALSE
```

### 5. Figures

Routed chunks can produce figures on local and remote daemons. knitr
records plots on the daemon and replays them on the host device.
litedown writes plot files on the daemon and transfers them to the
document’s figure directory. No additional chunk options are required:

``` r

#| compute: gpu
plot(iris$Petal.Length, iris$Sepal.Length, col = iris$Species)
```

![plot of chunk figure](figures/figure-1.png)

plot of chunk figure

### 6. Requirements and notes

- Install the document’s renderer package on every daemon used for
  routed chunks. Use the same renderer version on the host and daemon.
  The executor checks for the package before it evaluates each routed
  chunk. If the package is unavailable, the executor reports an error.
  No packages are loaded on the daemon in advance.
- For knitr chunks that produce plots, use the same R version on the
  host and daemon. Recorded plots are not portable across R or graphics
  engine versions.
- Relative paths in routed chunks use the daemon’s working directory and
  filesystem, not those of the host.
- Options that the host evaluates after the chunk, such as knitr’s
  `eval.after`, cannot access daemon state.
- The renderer caches output from routed chunks in the same way as local
  chunks. knitr stores the cache on the host, so a cached chunk is not
  sent to the daemon again. If you use fresh daemons with a warm cache,
  later chunks cannot access state created by earlier cached chunks.
  litedown stores the cache on the daemon’s filesystem. This cache is
  effective for local daemons only.
- Routed chunks use the daemon’s random number stream. A call to
  [`set.seed()`](https://rdrr.io/r/base/Random.html) on the host does
  not make routed chunks reproducible. Set the `seed` argument in
  [`daemons()`](https://mirai.r-lib.org/dev/reference/daemons.md)
  instead.
- You can call
  [`register_render()`](https://mirai.r-lib.org/dev/reference/register_render.md)
  more than once. If you reset daemons with `daemons(0)` during
  rendering, call
  [`register_render()`](https://mirai.r-lib.org/dev/reference/register_render.md)
  again. This re-runs the single-daemon check on the replacement
  daemons.
- Chunks on the same profile evaluate sequentially in one process. Chunk
  routing does not parallelize code within a chunk. Use
  [`mirai()`](https://mirai.r-lib.org/dev/reference/mirai.md) or
  [`mirai_map()`](https://mirai.r-lib.org/dev/reference/mirai_map.md)
  for parallel work inside a chunk.
