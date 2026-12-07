test_that("local and ephemeral daemons use the static script launcher", {
  skip_unless_extended_connection()

  launch_args <- mirai(commandArgs(FALSE))[]
  expect_true(any(startsWith(launch_args, "--file=") & endsWith(launch_args, "mirai-child.R")))
})

test_that("mirai tasks and daemon compute profiles work", {
  skip_unless_connection()
  rng_kind <- RNGkind()
  had_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  seed <- if (had_seed) get(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit(
    {
      RNGkind(rng_kind[[1L]], rng_kind[[2L]], rng_kind[[3L]])
      if (had_seed) {
        assign(".Random.seed", seed, envir = globalenv())
      } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
        rm(".Random.seed", envir = globalenv())
      }
    },
    add = TRUE
  )

  .n <- function() m
  m <- mirai(
    {
      Sys.sleep(0.1)
      q <- m + .n() + 2L
      q / m
    },
    m = 2L,
    .args = environment(),
    .timeout = 2000L
  )
  expect_identical(call_mirai(m), m)
  expect_type(attr(m, "id"), "integer")
  if (!is_error_value(m$data)) {
    expect_true(m$data == 3L)
  }
  `lang obj` <- quote(m + n + 2L)
  args <- c(m = 2L, n = 4L)
  m <- mirai(.expr = `lang obj`, .args = args, .timeout = 2000L)
  if (!is_error_value(call_mirai(m)$data)) {
    expect_true(m$data == 8L)
  }
  expect_false(stop_mirai(m))
  m <- mirai(mirai::on_daemon(), .timeout = 2000L)
  if (!is_error_value(m[])) {
    expect_true(m[])
  }

  d <- daemons(1L, dispatcher = FALSE, asyncdial = FALSE, seed = 1546L)
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)
  expect_setup_true(d)
  expect_printable(d)
  expect_true(daemons_set())
  me <- mirai(mirai::mirai(), .timeout = 2000L)[]
  expect_false(is.null(me))
  if (is_mirai_error(me)) {
    expect_type(me$stack.trace, "list")
  }
  if (is_mirai_error(me)) {
    expect_true(length(me$stack.trace) >= 2L)
  }
  if (is_mirai_error(me)) {
    expect_true(all(as.logical(lapply(me$stack.trace, is.language))))
  }
  if (is_mirai_error(me)) {
    expect_type(me$condition.class, "character")
  }
  if (is_mirai_error(me)) {
    expect_type(conditionMessage(me), "character")
  }
  if (is_mirai_error(me)) {
    expect_type(conditionCall(me), "language")
  }
  expect_false(is_mirai_interrupt(me))
  expect_s3_class(me, "errorValue")
  expect_printable(me)
  m <- mirai(mirai::on_daemon(), .timeout = 2000L)
  if (!is_error_value(m[])) {
    expect_true(m[])
  }
  df <- data.frame(a = 1, b = 2, .Random.seed = 0)
  dm <- mirai(as.matrix(df), .args = list(df = df), .timeout = 2000L)
  expect_true(is_mirai(call_mirai(dm)))
  expect_false(unresolved(dm))
  if (!is_error_value(dm$data)) {
    expect_true(inherits(dm$data, "matrix"))
  }
  expect_printable(dm)
  m1 <- mirai(Sys.sleep(0.1), .timeout = 200L)
  m2 <- mirai({}, .timeout = 200L)
  m3 <- mirai(Sys.sleep(0.1), .timeout = 200L)
  expect_true(race_mirai(list()) == 0L)
  ml <- list(m1, m2, m3)
  while (length(ml)) {
    idx <- race_mirai(ml)
    expect_type(idx, "integer")
    expect_true(idx >= 1L && idx <= length(ml))
    expect_s3_class(ml[[idx]], "mirai")
    ml <- ml[-idx]
  }
  expect_type(info(), "integer")
  expect_type(status()[["connections"]], "integer")
  expect_type(status()[["daemons"]], "character")
  mlc <- launch_remote()
  expect_type(mlc, "character")
  expect_s3_class(mlc, "miraiLaunchCmd")
  expect_printable(mlc)
  expect_snapshot(
    launch_remote(1L, remote = remote_config(command = "echo", args = "invalid")),
    cran = TRUE,
    error = TRUE
  )
  expect_snapshot(
    launch_remote(
      3L,
      remote = remote_config(command = "echo", args = list(c("test", "."), c("test", ".")))
    ),
    cran = TRUE,
    error = TRUE
  )
  expect_false(daemons(0L))

  new_daemons <- daemons(
    1L,
    dispatcher = FALSE,
    maxtasks = 10L,
    walltime = 10000L,
    idletime = 20000L,
    cleanup = FALSE,
    output = TRUE,
    .compute = "new"
  )
  on.exit(
    {
      if (daemons_set("new")) daemons(0L, .compute = "new")
    },
    add = TRUE
  )
  expect_setup_true(new_daemons)
  expect_type(nextget("url", .compute = "new"), "character")
  expect_type(nextstream(.compute = "new"), "integer")
  expect_true(require_daemons("new", call = environment()))
  run_checks_on <- function(.compute, check) {
    local_daemons(.compute)
    check
  }
  run_checks_on("new", expect_type(everywhere({}, as.environment(df)), "list"))
  expect_true(status()$connections == 0L)
  with_daemons("new", {
    mn <- mirai("test1")
    mp <- mirai(b + 1)
  })
  Sys.sleep(1L)
  if (!unresolved(mn$data)) {
    expect_true(mn$data == "test1")
  }
  if (!unresolved(mp$data)) {
    expect_true(mp$data == 3)
  }
  expect_type(status(.compute = "new")[["connections"]], "integer")
  expect_snapshot(mirai_map(1:2, "a function", .compute = "new"), cran = TRUE, error = TRUE)
  expect_false(daemons(0L, .compute = "new"))
})

test_that("URL-based daemon configurations work", {
  skip_unless_connection()
  rng_kind <- RNGkind()
  had_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  seed <- if (had_seed) get(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit(
    {
      RNGkind(rng_kind[[1L]], rng_kind[[2L]], rng_kind[[3L]])
      if (had_seed) {
        assign(".Random.seed", seed, envir = globalenv())
      } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
        rm(".Random.seed", envir = globalenv())
      }
    },
    add = TRUE
  )

  d <- daemons(url = value <- local_url(), dispatcher = FALSE)
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)
  expect_setup_true(d)
  expect_identical(status()$daemons, value)
  expect_identical(nextget("url"), value)
  expect_type(
    launch_remote(
      remote = remote_config(
        command = "echo",
        args = list(c("Test out:", ".", ">/dev/null")),
        rscript = "/usr/lib/R/bin/Rscript"
      )
    ),
    "character"
  )
  expect_snapshot(
    launch_remote(remote = ssh_config("ssh://127.0.0.1:5456", tunnel = TRUE)),
    cran = TRUE,
    error = TRUE
  )
  expect_false(daemons(0L))
  d <- daemons(
    n = 2L,
    url = value <- "ws://:0",
    dispatcher = FALSE,
    remote = remote_config(quote = TRUE)
  )
  expect_setup_true(d)
  expect_true(status()$daemons != value)
  expect_false(daemons(0L))
})
