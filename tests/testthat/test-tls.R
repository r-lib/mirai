test_that("TLS launch commands work on Unix", {
  skip_unless_extended_connection()
  skip_if_not(.Platform$OS.type == "unix")
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  cfg <- serial_config("custom", function(x) serialize(x, NULL), unserialize)
  setup <- daemons(url = host_url(tls = TRUE), pass = "test", serial = cfg)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_type(
    launch_remote(
      remote = cluster_config(
        command = "/bin/sh",
        options = "#SBATCH",
        rscript = file.path(R.home("bin"), "Rscript")
      )
    ),
    "character"
  )
})

test_that("TLS daemon launching and certificate configuration work", {
  skip_unless_extended_connection()
  local_rng_state()
  daemons_active <- FALSE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)

  cfg <- serial_config("custom", function(x) serialize(x, NULL), unserialize)
  setup <- daemons(url = host_url(tls = TRUE), pass = "test", serial = cfg)
  daemons_active <- TRUE
  expect_setup_true(setup)
  expect_type(
    launch_remote(
      2L,
      remote = http_config(url = "http://127.0.0.1:0", data = '{"cmd":"%s"}')
    ),
    "list"
  )
  expect_type(
    launch_remote(
      1L,
      remote = http_config(
        url = "http://127.0.0.1:0",
        data = function(label) sprintf('{"cmd":"%%s","label":"%s"}', label),
        label = "x",
        cookie = "abc",
        token = function() "xyz"
      )
    ),
    "list"
  )
  expect_true(launch_local(1L) == 1L)
  everywhere({})
  q <- quote({
    list2env(list(b = 2), envir = globalenv())
    0L
  })
  mm <- everywhere(q)
  expect_type(mm, "list")
  expect_true(sum(collect_mirai(mm, ".flat")) == 0L)
  m <- mirai(b, .timeout = 1000)
  if (!is_error_value(m[])) expect_true(m[] == 2L)
  reset <- daemons(0)
  expect_false(reset)
  daemons_active <- !isFALSE(reset)

  test_tls <- function(cert) {
    file <- tempfile()
    on.exit(unlink(file))
    cat(cert[["server"]], file = file)
    daemons(url = "tls+tcp://127.0.0.1:0", tls = file, tlscert = cert[["client"]]) &&
      is.character(nextget("tls")) &&
      grepl("cert.pem", launch_remote(tlscert = "cert.pem"), fixed = TRUE) &&
      daemons(0L)
  }
  cert <- nanonext::write_cert(cn = "127.0.0.1")
  daemons_active <- TRUE
  expect_false(test_tls(cert))
})
