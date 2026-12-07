test_that("mirai cancellation preserves daemon state", {
  skip_unless_extended_connection()
  local_rng_state()

  original_default_packages <- Sys.getenv("R_DEFAULT_PACKAGES", unset = NA_character_)
  on.exit(restore_env_var("R_DEFAULT_PACKAGES", original_default_packages), add = TRUE)
  Sys.unsetenv("R_DEFAULT_PACKAGES")

  setup <- daemons(1, dispatcher = TRUE, cleanup = FALSE)
  daemons_active <- TRUE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)
  expect_setup_true(setup)

  m1 <- mirai({
    Sys.sleep(1)
    res <<- "m1 done"
  })
  m2 <- mirai({
    Sys.sleep(1)
    res <<- "m2 done"
  })
  Sys.sleep(0.1)
  expect_true(stop_mirai(m2))
  expect_true(stop_mirai(m1))
  expect_true(m2$data >= 20L)
  expect_true(m1$data >= 20L)
  expect_s3_class(mirai(res)[], "errorValue")

  m <- mirai_map(1:10, function(x) {
    Sys.sleep(2)
    y <<- TRUE
  })
  Sys.sleep(0.1)
  s <- stop_mirai(m)
  expect_true(all(m[] >= 20L))
  expect_s3_class(mirai(y)[], "errorValue")
  expect_identical(s, !logical(10L))
  expect_equal(info()[["connections"]], 1L)
  expect_length(nextget("url"), 1L)
  expect_s3_class(launch_remote(1), "miraiLaunchCmd")

  for (i in 1:25) {
    m <- mirai_map(1:5, function(x) {
      Sys.sleep(0.01)
      stop("error")
    })
    tryCatch(m[.stop], error = identity)
  }
  expect_equal(info()[["connections"]], 1L)
  # Instantly-erroring tasks stress the cancellation timing window.
  for (i in 1:50) {
    m <- mirai_map(1:5, function(x) stop("error"))
    tryCatch(m[.stop], error = identity)
  }
  expect_equal(info()[["connections"]], 1L)

  ns <- getNamespace("mirai")
  original_cli <- mock_binding(ns, "cli_enabled", FALSE)
  cli_mocked <- TRUE
  on.exit(if (cli_mocked) restore_binding(ns, "cli_enabled", original_cli), add = TRUE)
  mp <- mirai_map(30, Sys.sleep)
  stop_mirai(mp)
  expect_snapshot(mp[.stop], error = TRUE)
  mp <- mirai_map(0L, function(x) {
    signalCondition(structure(class = c("interrupt", "condition"), list()))
  })
  expect_snapshot(mp[.stop], error = TRUE)
  restore_binding(ns, "cli_enabled", original_cli)
  cli_mocked <- FALSE

  if (original_cli) {
    mp <- mirai_map(30, Sys.sleep)
    stop_mirai(mp)
    err <- tryCatch(mp[.stop], error = identity)
    expect_true(is.null(err$parent) || is.character(conditionMessage(err$parent)))
  }

  everywhere({
    assign("lk", 0L, envir = globalenv())
    lockBinding("lk", globalenv())
  })
  e <- mirai(0L, lk = 1L, .timeout = 1000)[]
  if (is_mirai_error(e)) {
    expect_null(e$stack.trace)
  } else {
    expect_s3_class(e, "errorValue")
    expect_equal(unclass(e), 5L)
  }
  a <- mirai("alive", .timeout = 1000)[]
  if (!is_error_value(a)) {
    expect_equal(a, "alive")
  }
  expect_false(reset <- daemons(0))
  daemons_active <- !isFALSE(reset)
})
