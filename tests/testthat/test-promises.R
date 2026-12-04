test_that("mirai integrates with promises", {
  skip_unless_connection()
  skip_if_not_installed("promises")
  skip_unless_extended()
  local_rng_state()

  setup <- daemons(1, notused = "wrongtype")
  daemons_active <- TRUE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)
  expect_setup_true(setup)

  expect_true(grepl("://", launch_remote(1L), fixed = TRUE))
  expect_true(promises::is.promise(p1 <- promises::as.promise(mirai("completed"))))
  expect_true(promises::is.promise(p2 <- promises::`%...>%`(mirai(Sys.sleep(0.1)), identity())))
  expect_true(promises::is.promise(p3 <- promises::as.promise(call_mirai(mirai("completed")))))
  expect_true(promises::is.promise(promises::then(
    mirai(stop()),
    identity,
    function(x) expect_true(inherits(x, "simpleError"))
  )))
  nanonext::run_event_loop(1000L)
  expect_true(promises::is.promise(promises::then(
    mirai(Sys.sleep(0.1), .timeout = 10),
    identity,
    function(x) expect_true(inherits(x, "simpleError"))
  )))
  nanonext::run_event_loop(1000L)
  expect_true(promises::is.promise(promises::then(
    call_mirai(mirai(stop())),
    identity,
    function(x) expect_true(inherits(x, "simpleError"))
  )))
  nanonext::run_event_loop(1000L)
  expect_true(promises::is.promise(promises::then(
    call_mirai(mirai(Sys.sleep(0.1), .timeout = 10)),
    identity,
    function(x) expect_true(inherits(x, "simpleError"))
  )))
  nanonext::run_event_loop(1000L)

  expect_true(mirai_map(0:1, function(x) x, .promise = identity)[][[1L]] == 0L)
  mat <- matrix(1:4, nrow = 2L)
  dimnames(mat) <- list(c("a", "b"), c("y", "x"))
  expect_true(is_mirai_map(mp <- mirai_map(mat, function(x, y) x - y, .promise = list(identity))))
  expect_true(promises::is.promise(promises::as.promise(mp)))
  expect_true(all(mp[.flat, .stop] == 2L))
  expect_identical(names(mp[]), c("a", "b"))
  expect_s3_class(
    mirai_map(1, function(x) stop(x), .promise = list(identity, identity))[][[1L]],
    "errorValue"
  )
  nanonext::run_event_loop(1000L)
  expect_false(reset <- daemons(NULL))
  daemons_active <- !isFALSE(reset)
})
