test_that("daemon limits are enforced", {
  skip_unless_extended_connection()
  local_rng_state()

  sock <- nanonext::socket("req", listen = url <- local_url())
  socket_open <- TRUE
  on.exit(if (socket_open) close(sock), add = TRUE)
  expect_true(
    daemon(url, dispatcher = FALSE, autoexit = FALSE, output = TRUE, walltime = 500) == 2L
  )
  expect_true(
    daemon(url, dispatcher = FALSE, autoexit = FALSE, output = TRUE, idletime = 100) == 1L
  )
  close(sock)
  socket_open <- FALSE

  setup <- daemons(1, cleanup = FALSE, maxtasks = 2L)
  daemons_active <- TRUE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)
  expect_setup_true(setup)
  profile_set <- daemons_set("default")
  expect_setup_true(profile_set)

  expect_true(mirai(1)[] == mirai(1)[])
  m <- mirai(0L)
  while (
    {
      res <- info()
      res[["connections"]] > 0L || res[["awaiting"]] != 1L
    }
  ) {
    Sys.sleep(0.05)
  }
  expect_true(res[["connections"]] == 0L)
  expect_true(res[["awaiting"]] == 1L)
  expect_true(launch_local(1, idletime = 5000L, walltime = 500L) == 1L)
  expect_true(m[] == 0L)
  while (info()[["connections"]] > 0L) {
    Sys.sleep(0.05)
  }
  res <- info()
  expect_true(res[["connections"]] == 0L)
  expect_true(res[["cumulative"]] == 2L)
  expect_false(reset <- daemons(0))
  daemons_active <- !isFALSE(reset)

  setup <- daemons(1, dispatcher = FALSE, maxtasks = 1L)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_true(mirai(0L)[] == 0L)
  while (info()[["connections"]] > 0L) {
    Sys.sleep(0.05)
  }
  expect_true(info()[["connections"]] == 0L)
  expect_true(launch_local(1, idletime = 200L, walltime = 1000L) == 1L)
  expect_true(mirai(0)[] == 0L)
  while (info()[["connections"]] > 0L) {
    Sys.sleep(0.05)
  }
  res <- info()
  expect_true(res[["connections"]] == 0L)
  expect_true(is.na(res[["cumulative"]]))
  expect_false(reset <- daemons(0))
  daemons_active <- !isFALSE(reset)
})
