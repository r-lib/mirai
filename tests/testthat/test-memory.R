test_that("memory accounting reports configured limits", {
  skip_unless_extended_connection()
  local_rng_state()
  daemons(0L)
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  expect_null(status()[["memory"]])
  setup <- daemons(1, dispatcher = FALSE)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_null(status()[["memory"]])
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  setup <- daemons(1, memory = NULL)
  daemons_active <- TRUE
  expect_setup_true(setup)
  qs <- status()[["memory"]]
  expect_type(qs, "double")
  expect_length(qs, 3L)
  expect_equal(qs[["used"]], 0L)
  expect_equal(qs[["peak"]], 0L)
  expect_identical(qs[["capacity"]], NA_real_)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  for (mem in list(0, -1, NA_real_, Inf)) {
    setup <- daemons(1, memory = mem)
    daemons_active <- TRUE
    expect_setup_true(setup)
    expect_equal(collect_mirai(mirai(1L + 1L)), 2L)
    expect_identical(status()[["memory"]][["capacity"]], NA_real_)
    reset <- daemons(0L)
    expect_false(reset)
    daemons_active <- !isFALSE(reset)
  }
})

test_that("memory accounting tracks queue occupancy", {
  skip_unless_extended_connection()
  local_rng_state()
  daemons(0L)
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  setup <- daemons(url = local_url(), memory = 1)
  daemons_active <- TRUE
  expect_setup_true(setup)
  m1 <- mirai(Sys.sleep(0.1))
  while (status()[["memory"]][["used"]] == 0) {
    Sys.sleep(0.05)
  }
  launch_local(1L)
  expect_null(call_mirai(m1)$data)
  while (status()[["memory"]][["used"]] > 0) {
    Sys.sleep(0.05)
  }
  qs <- status()[["memory"]]
  expect_equal(qs[["used"]], 0L)
  expect_true(qs[["peak"]] > 0)
  expect_equal(qs[["capacity"]], 1)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  setup <- daemons(url = local_url(), memory = 1)
  daemons_active <- TRUE
  expect_setup_true(setup)
  m <- mirai(Sys.sleep(0.1))
  while (status()[["memory"]][["used"]] == 0) {
    Sys.sleep(0.05)
  }
  expect_true(stop_mirai(m))
  while (status()[["memory"]][["used"]] > 0) {
    Sys.sleep(0.05)
  }
  qs <- status()[["memory"]]
  expect_equal(qs[["used"]], 0L)
  expect_true(qs[["peak"]] > 0)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  setup <- daemons(1, memory = 1)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_identical(mirai_map(1:4, function(x) x + 1L)[.flat], 2:5)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)
})

test_that("try_mirai submits with and without dispatcher", {
  skip_unless_extended_connection()
  local_rng_state()
  daemons(0L)
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  setup <- daemons(1, dispatcher = FALSE)
  daemons_active <- TRUE
  expect_setup_true(setup)
  m_nd <- try_mirai(1L + 1L)
  expect_s3_class(m_nd, "mirai")
  expect_equal(collect_mirai(m_nd), 2L)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  setup <- daemons(1)
  daemons_active <- TRUE
  expect_setup_true(setup)
  m_unb <- try_mirai(2L + 2L)
  expect_s3_class(m_unb, "mirai")
  expect_equal(collect_mirai(m_unb), 4L)
  m_a <- mirai(3L + 4L)
  m_b <- try_mirai(5L + 6L)
  expect_s3_class(m_a, "mirai")
  expect_s3_class(m_b, "mirai")
  expect_equal(collect_mirai(m_a), 7L)
  expect_equal(collect_mirai(m_b), 11L)
  qexpr <- quote(7L * 8L)
  m_sym <- try_mirai(qexpr)
  expect_s3_class(m_sym, "mirai")
  expect_equal(collect_mirai(m_sym), 56L)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)
})

test_that("try_mirai rejects without blocking and preserves RNG state", {
  skip_unless_extended_connection()
  local_rng_state()
  daemons(0L)
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  setup <- daemons(url = local_url(), memory = 0.01)
  daemons_active <- TRUE
  expect_setup_true(setup)
  big <- runif(2000L)
  m1 <- try_mirai(NULL, .args = list(big = big))
  expect_s3_class(m1, "mirai")
  while (info()[["awaiting"]] < 1L) {
    Sys.sleep(0.05)
  }
  t0 <- Sys.time()
  m_rej <- try_mirai(NULL, .args = list(big = big))
  expect_null(m_rej)
  expect_true(as.numeric(Sys.time() - t0, units = "secs") < 0.05)
  expect_true(info()[["awaiting"]] >= 1L)
  rejected <- vector("list", 100L)
  t0 <- Sys.time()
  for (i in seq_len(100L)) {
    rejected[i] <- list(try_mirai(NULL, .args = list(big = big)))
  }
  expect_true(as.numeric(Sys.time() - t0, units = "secs") < 1)
  for (i in seq_len(100L)) {
    expect_null(rejected[[i]])
  }
  expect_false(stop_mirai(NULL))
  launch_local(1L)
  expect_null(call_mirai(m1)$data)
  while (info()[["awaiting"]] > 0L) {
    Sys.sleep(0.05)
  }
  m_ok <- try_mirai(1L + 1L)
  expect_s3_class(m_ok, "mirai")
  expect_equal(collect_mirai(m_ok), 2L)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  setup <- daemons(url = local_url(), memory = 0.01, seed = 42L)
  daemons_active <- TRUE
  expect_setup_true(setup)
  big <- runif(2000L)
  m1 <- try_mirai(NULL, .args = list(big = big))
  expect_s3_class(m1, "mirai")
  while (info()[["awaiting"]] < 1L) {
    Sys.sleep(0.05)
  }
  stream_before <- nextget("stream")
  for (i in seq_len(5L)) {
    expect_null(try_mirai(NULL, .args = list(big = big)))
  }
  expect_identical(nextget("stream"), stream_before)
  launch_local(1L)
  expect_null(call_mirai(m1)$data)
  reset <- daemons(0L)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)
})
