# Report-only benchmark for mirai's per-task transport costs. Prints each
# result as it lands and a summary at the end; asserts no performance threshold.
#
#   1. sequential round-trip  evaluate 1L, 1 daemon: submit + collect loop
#   2. burst throughput       evaluate 1L, 1 daemon: submit n, then collect n
#   3. parallel map           trivial f over 10,000 elements, 4 daemons
#   4. payload round-trip     identity task on numeric vectors of 8,000 /
#                             800,000 / 8,000,000 bytes, 1 daemon: data both ways
#
# Every scenario runs with dispatcher = TRUE and FALSE. Timings are best-of-3
# after warm-up, with the range across repetitions shown.
#
# Install the checkout first so the benchmark does not use a stale installed copy:
#   R CMD INSTALL .
#   Rscript dev/bench/mirai-bench.R

library(mirai)

REPS <- 3L
WARMUP <- 200L
results <- list()

format_value <- function(value) {
  formatC(value, format = "f", digits = 1, big.mark = ",")
}

note <- function(scenario, framework, values, unit, best = min) {
  best_value <- best(values)
  cat(sprintf(
    "  %-18s %12s %-8s [%s-%s]\n",
    framework,
    format_value(best_value),
    unit,
    format_value(min(values)),
    format_value(max(values))
  ))
  results[[length(results) + 1L]] <<- data.frame(
    scenario = scenario,
    framework = framework,
    best = best_value,
    lower = min(values),
    upper = max(values),
    unit = unit,
    stringsAsFactors = FALSE
  )
}

timed <- function(expr) {
  t0 <- nanonext::mclock()
  expr
  nanonext::mclock() - t0 # ms
}

measure <- function(f) {
  vapply(seq_len(REPS), function(i) timed(f()), numeric(1))
}

# Keep each measured loop inline in f: a closure call per operation would be
# visible in these per-operation rows.
note_us <- function(scenario, framework, ops, f, unit = "us/task") {
  elapsed <- measure(f)
  note(scenario, framework, elapsed * 1000 / ops, unit)
}

note_rate <- function(scenario, framework, ops, f, unit = "tasks/s") {
  elapsed <- measure(f)
  note(scenario, framework, ops * 1000 / elapsed, unit, best = max)
}

warmup <- function(f, n = WARMUP) {
  for (i in seq_len(n)) {
    f()
  }
}

with_daemons <- function(n, dispatcher, f) {
  daemons(n, dispatcher = dispatcher)
  on.exit(daemons(0L), add = TRUE)
  f(if (dispatcher) "mirai dispatcher" else "mirai direct")
}

each_daemons <- function(n, f) {
  for (dispatcher in c(TRUE, FALSE)) {
    with_daemons(n, dispatcher, f)
  }
}

cat(sprintf("mirai %s | nanonext %s\n", packageVersion("mirai"), packageVersion("nanonext")))
cat(sprintf(
  "R %s | %s | %s %s\n",
  getRversion(),
  R.version[["platform"]],
  Sys.info()[["sysname"]],
  Sys.info()[["release"]]
))
cat("mirai library: ", find.package("mirai"), "\n", sep = "")

# 1. sequential round-trip -----------------------------------------------------

cat("\n== 1. sequential round-trip (evaluate 1L, 1 daemon) ==\n")
n <- 2000L

each_daemons(1L, function(framework) {
  if (!identical(mirai(1L)[], 1L)) {
    stop("mirai sequential roundtrip mismatch")
  }
  warmup(function() mirai(1L)[])
  note_us(
    "sequential rt",
    framework,
    n,
    function() {
      for (i in seq_len(n)) {
        mirai(1L)[]
      }
    },
    unit = "us/rt"
  )
})

# 2. burst throughput ----------------------------------------------------------

cat("\n== 2. burst throughput (evaluate 1L, 1 daemon) ==\n")
n <- 10000L

each_daemons(1L, function(framework) {
  warmup(function() mirai(1L)[])
  note_rate("burst", framework, n, function() {
    tasks <- vector("list", n)
    for (i in seq_len(n)) {
      tasks[[i]] <- mirai(1L)
    }
    for (i in seq_len(n)) {
      invisible(tasks[[i]][])
    }
  })
})

# 3. parallel map --------------------------------------------------------------

cat("\n== 3. parallel map (trivial f over 10,000 elements, 4 daemons) ==\n")
n <- 10000L
x <- runif(n)
f <- function(v) v + 1

each_daemons(4L, function(framework) {
  invisible(mirai_map(x[seq_len(WARMUP)], f)[])
  note_us(
    "map trivial f",
    framework,
    n,
    function() {
      invisible(mirai_map(x, f)[])
    },
    unit = "us/elt"
  )
})

# 4. payload round-trip --------------------------------------------------------

cat("\n== 4. payload round-trip (identity task on a numeric vector) ==\n")

set.seed(42)
payloads <- list(list(size = 1e3, n = 1000L), list(size = 1e5, n = 200L), list(size = 1e6, n = 30L))
payloads <- lapply(payloads, function(payload) {
  payload[["x"]] <- runif(payload[["size"]])
  payload
})

payload_label <- function(size) {
  sprintf("payload %s B", formatC(8 * size, format = "d", big.mark = ","))
}

each_daemons(1L, function(framework) {
  mirai(NULL)[]
  for (payload in payloads) {
    x <- payload[["x"]]
    n <- payload[["n"]]
    if (!identical(mirai(x, .args = list(x = x))[], x)) {
      stop("mirai payload roundtrip mismatch")
    }
    note_us(
      payload_label(payload[["size"]]),
      framework,
      n,
      function() {
        for (i in seq_len(n)) {
          mirai(x, .args = list(x = x))[]
        }
      },
      unit = "us/rt"
    )
  }
})

# summary ----------------------------------------------------------------------

cat("\n== summary (best of 3; range across repetitions) ==\n")
df <- do.call(rbind, results)
df <- df[order(match(df[["scenario"]], unique(df[["scenario"]]))), ]
cat(
  sprintf(
    "  %-20s %-18s %12s %-8s [%s-%s]\n",
    df[["scenario"]],
    df[["framework"]],
    format_value(df[["best"]]),
    df[["unit"]],
    format_value(df[["lower"]]),
    format_value(df[["upper"]])
  ),
  sep = ""
)
