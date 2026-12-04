test_that("dispatcher configuration, launching, and synchronous profiles work", {
  skip_unless_extended_connection()
  local_rng_state()
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  setup <- daemons(url = "ws://:0", correctype = 0L, token = TRUE)
  daemons_active <- TRUE
  expect_setup_true(setup)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  setup <- with(
    daemons(url = "tcp://:0", correcttype = c(1, 0), token = TRUE),
    {8L - 9L + 1L}
  )
  daemons_active <- TRUE
  expect_setup_true(setup == 0L)
  setup <- daemons(url = local_url(), dispatcher = FALSE)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_true(launch_local() == 1L)
  m <- mirai(TRUE, .timeout = 1000)
  expect_true(race_mirai(list(m)) == 1L)
  expect_false(unresolved(m))
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  ns <- getNamespace("mirai")
  original_ll <- mock_binding(ns, ".limit_long", 10L)
  restore_ll <- TRUE
  on.exit(
    if (restore_ll) restore_binding(ns, ".limit_long", original_ll),
    add = TRUE,
    after = FALSE
  )
  original_lls <- mock_binding(ns, ".limit_long_secs", 1L)
  restore_lls <- TRUE
  on.exit(
    if (restore_lls) restore_binding(ns, ".limit_long_secs", original_lls),
    add = TRUE,
    after = FALSE
  )

  setup <- suppressMessages(daemons(n = 2, "ws://:0"))
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_type(nextget("dispatcher"), "externalptr")
  expect_true(length(nextget("url")) == 1L)
  status <- status()
  expect_type(status, "list")
  expect_true(status[["connections"]] == 0L)
  expect_type(status[["mirai"]], "integer")
  expect_true(status[["mirai"]][["awaiting"]] == 0L)
  expect_true(status[["mirai"]][["executing"]] == 0L)
  expect_true(status[["mirai"]][["completed"]] == 0L)
  setup <- daemons(2, correcttype = NA)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_true(status()[["connections"]] == 2L)
  expect_type(res <- mirai_map(c(1, 1), rnorm)[.progress], "list")
  expect_type(res[[1L]], "double")
  expect_type(res[[2L]], "double")

  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)
  msgs <- character()
  setup <- withCallingHandlers(
    daemons(n = 1, dispatcher = FALSE),
    message = function(m) {
      msgs <<- c(msgs, conditionMessage(m))
      invokeRestart("muffleMessage")
    }
  )
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_true(any(grepl("initial sync", msgs)))
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)
  restore_binding(ns, ".limit_long_secs", original_lls)
  restore_lls <- FALSE
  restore_binding(ns, ".limit_long", original_ll)
  restore_ll <- FALSE

  setup <- daemons(url = "tls+tcp://127.0.0.1:0", dispatcher = TRUE)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_type(
    launch_remote(
      remote = ssh_config(
        c("ssh://remotehost", "ssh://remotenode"),
        tunnel = TRUE,
        command = "echo"
      )
    ),
    "character"
  )
  expect_true(launch_local() == 1L)
  everywhere({})
  expect_true(grepl("CERTIFICATE", launch_remote(), fixed = TRUE))
  q <- quote(list2env(list(b = 2), envir = globalenv()))
  m <- mirai("Seattle", .timeout = 1000)
  if (!is_error_value(m[])) expect_true(m[] == "Seattle")
  od <- mirai(getOption("digits"), .timeout = 1000)[]
  if (!is_error_value(od)) {
    expect_true(
      mirai({
        options(digits = getOption("digits") + 1L)
        getOption("digits")
      })[] == od + 1L
    )
    expect_true(mirai(getOption("digits"))[] == od)
  }
  expect_s3_class(mirai(q(), .timeout = 1000)[], "errorValue")

  sync_active <- FALSE
  on.exit(if (sync_active) daemons(0L, .compute = "seq"), add = TRUE, after = FALSE)
  setup <- daemons(sync = TRUE, .compute = "seq")
  sync_active <- TRUE
  expect_setup_true(setup)
  with_daemons("seq", {
    everywhere({}, foo = "bar")
    expect_true(mirai(foo)[] == "bar")
    expect_error(launch_local(), "daemons cannot be launched", fixed = TRUE)
    expect_error(launch_remote(), "synchronous compute profiles", fixed = TRUE)
    task <- mirai(substitute())
  })
  sync_reset <- daemons(0, .compute = "seq")
  expect_false(sync_reset)
  sync_active <- !isFALSE(sync_reset)
  res <- task[]
  expect_true(missing(res))
  expect_type(.Random.seed, "integer")
})

test_that("mirai_map reports progress through cli", {
  skip_unless_extended_connection()
  skip_if_not_installed("cli")
  local_rng_state()
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  ns <- getNamespace("mirai")
  original_ll <- mock_binding(ns, ".limit_long", 10L)
  restore_ll <- TRUE
  on.exit(
    if (restore_ll) restore_binding(ns, ".limit_long", original_ll),
    add = TRUE,
    after = FALSE
  )
  original_lls <- mock_binding(ns, ".limit_long_secs", 1L)
  restore_lls <- TRUE
  on.exit(
    if (restore_lls) restore_binding(ns, ".limit_long_secs", original_lls),
    add = TRUE,
    after = FALSE
  )

  setup <- daemons(2, correcttype = NA)
  daemons_active <- TRUE
  expect_setup_true(setup)
  bar <- cli::cli_progress_bar(total = 6L)
  bar_active <- TRUE
  on.exit(
    if (bar_active) cli::cli_progress_done(id = bar),
    add = TRUE,
    after = FALSE
  )
  expect_type(
    res <- collect_mirai(
      mirai_map(c(1, 1), rnorm),
      list(.stop = TRUE, .progress = setNames(2L, bar))
    ),
    "list"
  )
  expect_true(getFromNamespace("clienv", "cli")[["progress"]][[bar]][["current"]] == 4)
  expect_type(collect_mirai(mirai_map(c(1, 1), rnorm), ".progress"), "list")
  expect_true(getFromNamespace("clienv", "cli")[["progress"]][[bar]][["current"]] == 4)
  expect_type(
    collect_mirai(
      mirai_map(c(1, 1), rnorm),
      list(.progress = list(name = "test", caller = "ignored", total = 100L))
    ),
    "list"
  )
  expect_type(
    collect_mirai(mirai_map(c(1, 1), rnorm), list(.progress = list("positional"))),
    "list"
  )
  cli::cli_progress_done(id = bar)
  bar_active <- FALSE
})
