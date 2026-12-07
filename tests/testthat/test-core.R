test_that("core daemon status starts empty", {
  daemons(0L)
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)

  expect_null(info())
  expect_type(status(), "list")
  expect_true(status()[["connections"]] == 0L)
  expect_true(status()[["daemons"]] == 0L)
  expect_false(daemons(0L))
})

test_that("mirai and daemon inputs are validated", {
  rng_kind <- RNGkind()
  had_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  seed <- if (had_seed) get(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit(
    {
      if (daemons_set()) {
        daemons(0L)
      }
      RNGkind(rng_kind[[1L]], rng_kind[[2L]], rng_kind[[3L]])
      if (had_seed) {
        assign(".Random.seed", seed, envir = globalenv())
      } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
        rm(".Random.seed", envir = globalenv())
      }
    },
    add = TRUE
  )

  expect_snapshot(mirai(), cran = TRUE, error = TRUE)
  expect_snapshot(mirai(a, 1), cran = TRUE, error = TRUE)
  expect_snapshot(mirai(a, foo = 1, 2), cran = TRUE, error = TRUE)
  expect_snapshot(mirai(a, .args = list(1)), cran = TRUE, error = TRUE)
  expect_snapshot(mirai_map(1:2, identity), cran = TRUE, error = TRUE)
  expect_snapshot(daemons(url = "URL"), cran = TRUE, error = TRUE)
  expect_snapshot(daemons(-1), cran = TRUE, error = TRUE)
  expect_snapshot(daemons(raw(0L)), cran = TRUE, error = TRUE)
  expect_snapshot(
    daemons(1, dispatcher = ""),
    cran = TRUE,
    error = TRUE,
    transform = normalize_if_error
  )
  expect_snapshot(
    daemons(url = local_url(), dispatcher = NA),
    cran = TRUE,
    error = TRUE,
    transform = normalize_if_error
  )
  expect_snapshot(daemons(url = host_url), cran = TRUE, error = TRUE)
  expect_snapshot(daemon("URL"), cran = TRUE, error = TRUE)
  expect_snapshot(launch_local(1L), cran = TRUE, error = TRUE)
  expect_snapshot(race_mirai(list()), cran = TRUE, error = TRUE)
  expect_false(daemons_set())
  expect_snapshot(require_daemons(), cran = TRUE, error = TRUE)
})

test_that("daemon errors are independent of cli availability", {
  ns <- getNamespace("mirai")
  if (mirai:::cli_enabled) {
    original_cli_enabled <- mock_binding(ns, "cli_enabled", FALSE)
    on.exit(restore_binding(ns, "cli_enabled", original_cli_enabled), add = TRUE)
  }

  expect_snapshot(mirai:::stop_d(NULL), cran = TRUE, error = TRUE)
  expect_snapshot(mirai:::stop_d("default"), cran = TRUE, error = TRUE)
})

test_that("URL and remote configurations are constructed", {
  expect_type(host_url(), "character")
  expect_type(names(host_url()), "character")
  expect_true(all(startsWith(host_url(tls = TRUE), "tls")))
  expect_true(all(grepl("5555", host_url(port = 5555), fixed = TRUE)))
  expect_identical(local_url(tcp = TRUE), "tcp://127.0.0.1:0")
  expect_true(grepl("5555", local_url(tcp = TRUE, port = 5555), fixed = TRUE))
  expect_type(ssh_config("ssh://remotehost"), "list")
  expect_type(ssh_config("ssh://remotehost", tunnel = TRUE), "list")
  expect_true(ssh_config("ssh://user@remotehost")$args[[1L]][2L] == "user@remotehost")
  expect_true(ssh_config("ssh://remotehost")$args[[1L]][2L] == "remotehost")
  expect_type(cluster_config(), "list")
  cfg <- http_config(
    url = "https://example.com",
    cookie = "abc",
    headers = c(`X-API-Key` = "k"),
    data = '{"cmd":"%s"}'
  )
  expect_type(cfg, "list")
  expect_true(cfg$type == "http")
  expect_true(cfg$url == "https://example.com")
  expect_true(cfg$cookie == "abc")
  expect_true(cfg$data == '{"cmd":"%s"}')
  expect_identical(cfg$headers, c(`X-API-Key` = "k"))
  expect_identical(cfg$dots, list())
  expect_type(http_config()$headers, "closure")
  expect_identical(
    http_config(data = '{"%s"}', cluster = "k8s", cpus = 4)$dots,
    list(cluster = "k8s", cpus = 4)
  )
})

test_that("conditions and developer interfaces retain their contracts", {
  r <- mirai:::mk_mirai_interrupt()
  expect_true(is_mirai_interrupt(r))
  expect_printable(r)
  r <- `class<-`("Error in: testing\n", c("miraiError", "errorValue", "try-error"))
  expect_true(is_mirai_error(r))
  expect_printable(r)
  expect_false(on_daemon())
  expect_true(mirai:::.DollarNames.miraiError(r, "c") == "class")
  expect_true(mirai:::is.promising.mirai())
  expect_true(mirai:::is.promising.mirai_map())
  expect_snapshot(everywhere({}), cran = TRUE, error = TRUE)
  expect_null(nextstream())
  for (i in 0:4) {
    expect_type(nextcode(i), "character")
  }
})

test_that("serialization configurations can be registered", {
  original_serial <- mirai:::.[["serial"]]
  on.exit(assign("serial", original_serial, envir = mirai:::.), add = TRUE)
  assign("serial", NULL, envir = mirai:::.)

  expect_null(register_serial("test_klass1", serialize, unserialize))
  expect_null(register_serial(
    c("test_klass2", "test_klass3"),
    list(serialize, serialize),
    list(unserialize, unserialize)
  ))
  expect_true(length(mirai:::.[["serial"]][[3L]]) == 3L)
})

test_that("daemon reset is idempotent", {
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)
  expect_false(daemons(0))
})
