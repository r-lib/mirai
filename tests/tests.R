# minitest - a minimal testing framework v0.0.6 --------------------------------
test_library <- function(package) library(package = package, character.only = TRUE)
test_true <- function(x) invisible(isTRUE(x) || {print(x); stop("the above was returned instead of TRUE")})
test_false <- function(x) invisible(isFALSE(x) || {print(x); stop("the above was returned instead of FALSE")})
test_null <- function(x) invisible(is.null(x) || {print(x); stop("the above was returned instead of NULL")})
test_notnull <- function(x) invisible(!is.null(x) || stop("returns NULL when expected to be not NULL"))
test_zero <- function(x) invisible(x == 0L || {print(x); stop("the above was returned instead of 0L")})
test_type <- function(type, x) invisible(typeof(x) == type || {stop("object of type '", typeof(x), "' was returned instead of '", type, "'")})
test_class <- function(class, x) invisible(inherits(x, class) || {stop("object of class '", paste(class(x), collapse = ", "), "' was returned instead of '", class, "'")})
test_equal <- function(a, b) invisible(a == b || {print(a); print(b); stop("the above expressions were not equal")})
test_identical <- function(a, b) invisible(identical(a, b) || {print(a); print(b); stop("the above expressions were not identical")})
test_print <- function(x) invisible(is.character(capture.output(print(x))) || stop("print output of expression cannot be captured as a character value"))
test_error <- function(x, containing = "") invisible(inherits(x <- tryCatch(x, error = identity), "error") && grepl(containing, x[["message"]], fixed = TRUE) || stop("Expected error message containing: ", containing, "\nActual error message: ", x[["message"]]))
mock_binding <- function(ns, name, value) { original <- ns[[name]]; unlockBinding(name, ns); ns[[name]] <- value; original }
restore_binding <- function(ns, name, value) { ns[[name]] <- value; lockBinding(name, ns) }
NOT_CRAN <- Sys.getenv("NOT_CRAN") == "true"
# ------------------------------------------------------------------------------

test_library("mirai")
connection <- !is_error_value(collect_mirai(mirai(TRUE, .timeout = 2000L)))
# render_profile() - validate renderer compute values
test_null(mirai:::render_profile(NULL))
test_null(mirai:::render_profile(TRUE))
test_identical(mirai:::render_profile("gpu"), "gpu")
test_error(mirai:::render_executor(identity, profile = FALSE), "invalid 'compute' chunk option")
test_error(mirai:::render_executor(identity, profile = 123), "invalid 'compute' chunk option")
test_error(mirai:::render_executor(identity, profile = NA), "invalid 'compute' chunk option")
# core tests
test_null(info())
test_type("list", status())
test_zero(status()[["connections"]])
test_zero(status()[["daemons"]])
test_false(daemons(0L))
test_error(mirai(), "missing expression, perhaps wrap in {}?")
test_error(mirai(a, 1), "all `...` arguments must be named")
test_error(mirai(a, foo = 1, 2), "all `...` arguments must be named")
test_error(mirai(a, .args = list(1)), "all items in `.args` must be named")
test_error(mirai_map(1:2, identity))
test_error(daemons(url = "URL"))
test_error(daemons(-1), "zero or greater")
test_error(daemons(raw(0L)), "must be numeric")
test_error(daemons(1, dispatcher = ""))
test_error(daemons(url = local_url(), dispatcher = NA))
test_error(daemons(url = host_url), "must be of type character")
test_error(daemon("URL"))
test_error(launch_local(1L), "daemons must be set")
test_error(race_mirai(list()), "daemons must be set")
test_false(daemons_set())
test_error(require_daemons())
if (mirai:::cli_enabled) {
  ns <- getNamespace("mirai")
  unlockBinding("cli_enabled", ns)
  ns[["cli_enabled"]] <- FALSE
  cli_disabled <- TRUE
} else {
  cli_disabled <- FALSE
}
test_error(mirai:::stop_d(NULL), "No daemons set.")
test_error(mirai:::stop_d("default"), "No daemons set for the 'default' compute profile.")
if (cli_disabled) {
  ns[["cli_enabled"]] <- TRUE
  lockBinding("cli_enabled", ns)
}
test_type("character", host_url())
test_type("character", names(host_url()))
test_true(all(startsWith(host_url(tls = TRUE), "tls")))
test_true(all(grepl("5555", host_url(port = 5555), fixed = TRUE)))
test_identical(local_url(tcp = TRUE), "tcp://127.0.0.1:0")
test_true(grepl("5555", local_url(tcp = TRUE, port = 5555), fixed = TRUE))
test_type("list", ssh_config("ssh://remotehost"))
test_type("list", ssh_config("ssh://remotehost", tunnel = TRUE))
test_equal(ssh_config("ssh://user@remotehost")$args[[1L]][2L], "user@remotehost")
test_equal(ssh_config("ssh://remotehost")$args[[1L]][2L], "remotehost")
test_type("list", cluster_config())
test_type("list", cfg <- http_config(url = "https://example.com", cookie = "abc", headers = c(`X-API-Key` = "k"), data = '{"cmd":"%s"}'))
test_equal(cfg$type, "http")
test_equal(cfg$url, "https://example.com")
test_equal(cfg$cookie, "abc")
test_equal(cfg$data, '{"cmd":"%s"}')
test_identical(cfg$headers, c(`X-API-Key` = "k"))
test_identical(cfg$dots, list())
test_type("closure", http_config()$headers)
test_identical(http_config(data = '{"%s"}', cluster = "k8s", cpus = 4)$dots, list(cluster = "k8s", cpus = 4))
test_true(is_mirai_interrupt(r <- mirai:::mk_mirai_interrupt()))
test_print(r)
test_true(is_mirai_error(r <- `class<-`("Error in: testing\n", c("miraiError", "errorValue", "try-error"))))
test_print(r)
test_false(on_daemon())
test_equal(mirai:::.DollarNames.miraiError(r, "c"), "class")
test_true(mirai:::is.promising.mirai())
test_true(mirai:::is.promising.mirai_map())
test_error(everywhere({}))
test_null(nextstream())
for (i in 0:4)
  test_type("character", nextcode(i))
test_null(register_serial("test_klass1", serialize, unserialize))
test_null(register_serial(c("test_klass2", "test_klass3"), list(serialize, serialize), list(unserialize, unserialize)))
test_equal(length(mirai:::.[["serial"]][[3L]]), 3L)
# mirai and daemons tests
connection && {
  Sys.sleep(1L)
  .n <- function() m
  m <- mirai({
    Sys.sleep(0.1)
    q <- m + .n() + 2L
    q / m
  }, m = 2L, .args = environment(), .timeout = 2000L)
  test_identical(call_mirai(m), m)
  test_type("integer", attr(m, "id"))
  if (!is_error_value(m$data)) test_equal(m$data, 3L)
  Sys.sleep(1L)
  `lang obj` <- quote(m + n + 2L)
  args <- c(m = 2L, n = 4L)
  m <- mirai(.expr = `lang obj`, .args = args, .timeout = 2000L)
  if (!is_error_value(call_mirai(m)$data)) test_equal(m$data, 8L)
  test_false(stop_mirai(m))
  Sys.sleep(1L)
  m <- mirai(mirai::on_daemon(), .timeout = 2000L)
  if (!is_error_value(m[])) test_true(m[])
  Sys.sleep(1L)
  test_true(d <- daemons(1L, dispatcher = FALSE, asyncdial = FALSE, seed = 1546L))
  test_print(d)
  test_true(daemons_set())
  me <- mirai(mirai::mirai(), .timeout = 2000L)[]
  test_notnull(me)
  if (is_mirai_error(me)) test_type("list", me$stack.trace)
  if (is_mirai_error(me)) test_true(length(me$stack.trace) >= 2L)
  if (is_mirai_error(me)) test_true(all(as.logical(lapply(me$stack.trace, is.language))))
  if (is_mirai_error(me)) test_type("character", me$condition.class)
  if (is_mirai_error(me)) test_type("character", conditionMessage(me))
  if (is_mirai_error(me)) test_type("language", conditionCall(me))
  test_false(is_mirai_interrupt(me))
  test_class("errorValue", me)
  test_print(me)
  m <- mirai(mirai::on_daemon(), .timeout = 2000L)
  if (!is_error_value(m[])) test_true(m[])
  df <- data.frame(a = 1, b = 2, .Random.seed = 0)
  dm <- mirai(as.matrix(df), .args = list(df = df), .timeout = 2000L)
  test_true(is_mirai(call_mirai(dm)))
  test_false(unresolved(dm))
  if (!is_error_value(dm$data)) test_class("matrix", dm$data)
  test_print(dm)
  m1 <- mirai(Sys.sleep(0.1), .timeout = 200L)
  m2 <- mirai({}, .timeout = 200L)
  m3 <- mirai(Sys.sleep(0.1), .timeout = 200L)
  test_zero(race_mirai(list()))
  ml <- list(m1, m2, m3)
  while (length(ml)) {
    idx <- race_mirai(ml)
    test_type("integer", idx)
    test_true(idx >= 1L && idx <= length(ml))
    test_class("mirai", ml[[idx]])
    ml <- ml[-idx]
  }
  test_type("integer", info())
  test_type("integer", status()[["connections"]])
  test_type("character", status()[["daemons"]])
  test_type("character", mlc <- launch_remote())
  test_class("miraiLaunchCmd", mlc)
  test_print(mlc)
  test_error(launch_remote(1L, remote = remote_config(command = "echo", args = "invalid")), "must be an element")
  test_error(launch_remote(3L, remote = remote_config(command = "echo", args = list(c("test", "."), c("test", ".")))), "must equal the length")
  test_false(daemons(0L))
  Sys.sleep(1L)
  test_true(daemons(1L, dispatcher = FALSE, maxtasks = 10L, walltime = 10000L, idletime = 20000L, cleanup = FALSE, output = TRUE, .compute = "new"))
  test_type("character", nextget("url", .compute = "new"))
  test_type("integer", nextstream(.compute = "new"))
  test_true(require_daemons("new", call = environment()))
  Sys.sleep(1.5)
  run_checks_on <- function(.compute, check) {
    local_daemons(.compute)
    check
  }
  run_checks_on("new", test_type("list", everywhere({}, as.environment(df))))
  test_zero(status()$connections)
  with_daemons("new", {
    mn <- mirai("test1")
    mp <- mirai(b + 1)
  })
  Sys.sleep(1L)
  if (!unresolved(mn$data)) test_equal(mn$data, "test1")
  if (!unresolved(mp$data)) test_equal(mp$data, 3)
  Sys.sleep(1L)
  test_type("integer", status(.compute = "new")[["connections"]])
  test_error(mirai_map(1:2, "a function", .compute = "new"), "must be of type function, not character")
  test_false(daemons(0L, .compute = "new"))
}
# additional daemons tests
connection && {
  Sys.sleep(1L)
  test_true(daemons(url = value <- local_url(), dispatcher = FALSE))
  test_identical(status()$daemons, value)
  test_identical(nextget("url"), value)
  test_type("character", launch_remote(remote = remote_config(command = "echo", args = list(c("Test out:", ".", ">/dev/null")), rscript = "/usr/lib/R/bin/Rscript")))
  test_error(launch_remote(remote = ssh_config("ssh://127.0.0.1:5456", tunnel = TRUE)), "127.0.0.1")
  test_false(daemons(0L))
  Sys.sleep(1L)
  test_true(daemons(n = 2L, url = value <- "ws://:0", dispatcher = FALSE, remote = remote_config(quote = TRUE)))
  test_true(status()$daemons != value)
  test_false(daemons(0L))
}
# mirai_map tests
connection && {
  Sys.sleep(1L)
  m <- with(daemons(1, dispatcher = FALSE, .compute = "ml"), {
    if (tryCatch(mirai_map(list(1, "a", 2), sum)[.stop], error = function(e) TRUE) &&
        tryCatch(mirai_map(list(1, "a", 2), sum)[.flat], error = function(e) TRUE))
      mirai_map(1:3, rnorm, .args = list(mean = 20, 2))[]
  })
  test_false(is_mirai_map(m))
  test_type("list", m)
  test_equal(length(m), 3L)
  test_true(all(as.logical(lapply(m, is.numeric))))
  Sys.sleep(1L)
  test_true(daemons(1, dispatcher = FALSE))
  mp <- mirai_map(list(x = "a"), function(...) do(...), do = function(x, y) sprintf("%s%s", x, y), .args = list("b"))
  test_print(mp)
  test_identical(collect_mirai(mp, list(.flat = TRUE))[["x"]], "ab")
  test_identical(call_mirai(mp)[["x"]][["data"]], "ab")
  mres <- mirai_map(data.frame(1:3, 3:1), sum, .args = list(3L))[.flat]
  test_true(all(mres == 7L))
  test_null(names(mres))
  test_true(all(mirai_map(list(c(a = 1, b = 1, c = 1), 3), sum)[.flat] == 3))
  test_error(mirai_map(list("a"), function(x) x + 1L)[.flat])
  test_type("language", mirai_map(list(quote(1+2)), identity)[][[1]])
  test_class("Date", mirai_map(data.frame(x = as.Date("2020-01-01")), identity)[][[1]])
  test_true(is_mirai_error(mirai_map(1:2, function(x) daemons(1))[][[1]]))
  test_error(mirai_map(1:2, identity, 1), "all `...` arguments must be named")
  test_identical(mirai_map(list(1, NULL), is.null)[], list(FALSE, TRUE))
  test_true(all(mirai_map(1:2, function(x) x + y, as.environment(list(y = 10)))[.flat] == 11:12))
  test_error(everywhere(), "missing expression, perhaps wrap in {}?")
  test_error(everywhere({}, 1), "all `...` arguments must be named")
  test_false(daemons(0L))
}
# parallel cluster tests
library(parallel)
connection && {
  Sys.sleep(1L)
  cluster <- make_cluster(1)
  test_class("miraiCluster", cluster)
  test_class("cluster", cluster)
  test_equal(length(cluster), 1L)
  test_class("miraiNode", cluster[[1]])
  test_print(cluster[[1]])
  test_type("list", cluster[1])
  test_type("character", launch_remote(cluster))
  test_type("character", launch_remote(cluster[[1L]]))
  test_type("list", status(cluster))
  clusterSetRNGStream(cluster, 123)
  j <- clusterEvalQ(cluster, expr = globalenv()[[".Random.seed"]])
  a <- parSapply(cluster, 1:4, runif)
  setDefaultCluster(cluster)
  res <- parLapply(X = 1:10, fun = rnorm)
  test_type("list", res)
  test_equal(length(res), 10L)
  test_type("double", res[[1L]])
  test_equal(length(res[[1L]]), 1L)
  test_type("double", res[[10L]])
  test_equal(length(res[[10L]]), 10L)
  res <- parLapplyLB(X = 1:10, fun = rnorm)
  test_type("list", res)
  test_equal(length(res), 10L)
  test_type("double", res[[1L]])
  test_equal(length(res[[1L]]), 1L)
  test_type("double", res[[10L]])
  test_equal(length(res[[10L]]), 10L)
  test_identical(parSapply(NULL, 1:4, factorial), c(1, 2, 6, 24))
  test_identical(parSapplyLB(NULL, 1:8, factorial), c(1, 2, 6, 24, 120, 720, 5040, 40320))
  df <- data.frame(a = c(1, 2, 3), b = c(6, 7, 8))
  test_identical(parApply(cluster, df, 2, sum), `names<-`(c(6, 21), c("a", "b")))
  test_identical(parCapply(cluster, df, sum), `names<-`(c(6, 21), c("a", "b")))
  test_identical(parRapply(cluster, df, sum), `names<-`(c(7, 9, 11), c("1", "2", "3")))
  res <- clusterEvalQ(expr = globalenv()[[".Random.seed"]][[1L]])
  test_type("integer", res[[1L]])
  test_error(clusterEvalQ(cluster, elephant()), "Error in elephant(): could not find function \"elephant\"")
  test_null(stop_cluster(cluster))
  Sys.sleep(1L)
  test_class("miraiCluster", cl <- make_cluster(1))
  test_true(attr(cl, "id") != attr(cluster, "id"))
  clusterSetRNGStream(cl, 123)
  k <- clusterEvalQ(cl, expr = globalenv()[[".Random.seed"]])
  b <- parSapply(cl, 1:4, runif)
  test_identical(j, k)
  test_identical(a, b)
  test_identical(clusterApply(cl, 1:2, get("+"), 3), list(4, 5))
  xx <- 1
  clusterExport(cl, "xx", environment())
  test_identical(clusterCall(cl, function(y) xx + y, 2), list(3))
  test_identical(clusterMap(cl, function(x, y) seq_len(x) + y, c(a =  1, b = 2, c = 3), c(A = 10, B = 0, C = -10)),
            list(a = 11, b = c(1, 2), c = c(-9, -8, -7)))
  test_identical(parSapply(cl, 1:20, get("+"), 3), as.double(4:23))
  test_null(stopCluster(cl))
  test_error(parLapply(cluster, 1:10, runif), "cluster is no longer active")
  Sys.sleep(1L)
  test_print(cl <- make_cluster(url = local_url()))
  test_null(stopCluster(cl))
  Sys.sleep(1L)
  test_print(cl <- make_cluster(n = 1, url = local_url(), remote = remote_config()))
  test_null(stopCluster(cl))
}
# load-balancing across multiple nodes with more tasks than nodes
connection && NOT_CRAN && {
  cl <- make_cluster(2)
  res <- parLapplyLB(cl, 1:6, function(i) i * 2L)
  test_identical(res, as.list(seq(2L, 12L, by = 2L)))
  test_identical(parSapplyLB(cl, 1:6, function(i) i + 1L), 2:7)
  test_null(stopCluster(cl))
}
# advanced daemons and dispatcher tests
connection && NOT_CRAN && {
  test_true(daemons(url = "ws://:0", correctype = 0L, token = TRUE))
  test_false(daemons(0L))
  test_zero(with(daemons(url = "tcp://:0", correcttype = c(1, 0), token = TRUE), {8L - 9L + 1L}))
  test_true(daemons(url = local_url(), dispatcher = FALSE))
  test_equal(launch_local(), 1L)
  m <- mirai(TRUE, .timeout = 1000)
  test_equal(race_mirai(list(m)), 1L)
  test_false(unresolved(m))
  test_false(daemons(0L))
  ns <- getNamespace("mirai")
  original_ll <- mock_binding(ns, ".limit_long", 10L)
  original_lls <- mock_binding(ns, ".limit_long_secs", 1L)
  suppressMessages(test_true(daemons(n = 2, "ws://:0")))
  test_type("externalptr", nextget("dispatcher"))
  test_equal(length(nextget("url")), 1L)
  status <- status()
  test_type("list", status)
  test_zero(status[["connections"]])
  test_type("integer", status[["mirai"]])
  test_zero(status[["mirai"]][["awaiting"]])
  test_zero(status[["mirai"]][["executing"]])
  test_zero(status[["mirai"]][["completed"]])
  test_true(daemons(2, correcttype = NA))
  test_equal(status()[["connections"]], 2L)
  test_type("list", res <- mirai_map(c(1,1), rnorm)[.progress])
  test_type("double", res[[1L]])
  test_type("double", res[[2L]])
  test_false(daemons(0L))
  msgs <- character()
  withCallingHandlers(
    test_true(daemons(n = 1, dispatcher = FALSE)),
    message = function(m) { msgs <<- c(msgs, conditionMessage(m)); invokeRestart("muffleMessage") }
  )
  test_true(any(grepl("initial sync", msgs)))
  test_false(daemons(0L))
  restore_binding(ns, ".limit_long_secs", original_lls)
  restore_binding(ns, ".limit_long", original_ll)
  test_true(daemons(url = "tls+tcp://127.0.0.1:0", dispatcher = TRUE))
  test_type("character", launch_remote(remote = ssh_config(c("ssh://remotehost", "ssh://remotenode"), tunnel = TRUE, command = "echo")))
  test_equal(launch_local(), 1L)
  everywhere({})
  test_true(grepl("CERTIFICATE", launch_remote(), fixed = TRUE))
  q <- quote(list2env(list(b = 2), envir = globalenv()))
  m <- mirai("Seattle", .timeout = 1000)
  if (!is_error_value(m[])) test_equal(m[], "Seattle")
  od <- mirai(getOption("digits"), .timeout = 1000)[]
  if (!is_error_value(od)) {
    test_equal(mirai({ options(digits = getOption("digits") + 1L); getOption("digits") })[], od + 1L)
    test_equal(mirai(getOption("digits"))[], od)
  }
  test_class("errorValue", mirai(q(), .timeout = 1000)[])
  test_true(daemons(sync = TRUE, .compute = "seq"))
  with_daemons("seq", {
    everywhere({}, foo = "bar")
    test_equal(mirai(foo)[], "bar")
    test_error(launch_local(), "daemons cannot be launched")
    test_error(launch_remote(), "synchronous compute profiles")
    task <- mirai(substitute())
  })
  test_false(daemons(0, .compute = "seq"))
  res <- task[]
  test_true(missing(res))
  test_type("integer", .Random.seed)
}
# TLS tests
connection && NOT_CRAN && {
  cfg <- serial_config("custom", function(x) serialize(x, NULL), unserialize)
  test_true(daemons(url = host_url(tls = TRUE), pass = "test", serial = cfg))
  if (.Platform$OS.type == "unix") test_type("character", launch_remote(remote = cluster_config(command = "/bin/sh", options = "#SBATCH", rscript = file.path(R.home("bin"), "Rscript"))))
  test_type("list", launch_remote(2L, remote = http_config(url = "http://127.0.0.1:0", data = '{"cmd":"%s"}')))
  test_type("list", launch_remote(1L, remote = http_config(url = "http://127.0.0.1:0", data = function(label) sprintf('{"cmd":"%%s","label":"%s"}', label), label = "x", cookie = "abc", token = function() "xyz")))
  test_equal(launch_local(1L), 1L)
  everywhere({})
  q <- quote({ list2env(list(b = 2), envir = globalenv()); 0L})
  mm <- everywhere(q)
  test_type("list", mm)
  test_zero(sum(collect_mirai(mm, ".flat")))
  m <- mirai(b, .timeout = 1000)
  if (!is_error_value(m[])) test_equal(m[], 2L)
  test_false(daemons(0))
  test_tls <- function(cert) {
    file <- tempfile()
    on.exit(unlink(file))
    cat(cert[["server"]], file = file)
    daemons(url = "tls+tcp://127.0.0.1:0", tls = file, tlscert = cert[["client"]]) &&
      is.character(nextget("tls")) &&
      grepl("cert.pem", launch_remote(tlscert = "cert.pem"), fixed = TRUE) &&
      daemons(0L)
  }
  test_false(test_tls(nanonext::write_cert(cn = "127.0.0.1")))
}
# memory tests
connection && NOT_CRAN && {
  # status() has no memory field with no profile / no dispatcher
  test_null(status()[["memory"]])
  test_true(daemons(1, dispatcher = FALSE))
  test_null(status()[["memory"]])
  test_false(daemons(0L))
  # Unlimited: memory = NULL → used/peak zero, capacity reported as NA
  test_true(daemons(1, memory = NULL))
  qs <- status()[["memory"]]
  test_type("double", qs)
  test_equal(length(qs), 3L)
  test_zero(qs[["used"]])
  test_zero(qs[["peak"]])
  test_identical(qs[["capacity"]], NA_real_)
  test_false(daemons(0L))
  # Degenerate inputs treated as unbounded (C normalizes to limit_bytes = 0)
  for (mem in list(0, -1, NA_real_, Inf)) {
    test_true(daemons(1, memory = mem))
    test_equal(collect_mirai(mirai(1L + 1L)), 2L)
    test_identical(status()[["memory"]][["capacity"]], NA_real_)
    test_false(daemons(0L))
  }
  # Queue accumulates with no daemon connected; peak retained after drain.
  # Verifying via peak (monotonic high-watermark) after drain is robust to
  # cross-thread visibility latency in queue accounting.
  test_true(daemons(url = local_url(), memory = 1))
  m1 <- mirai(Sys.sleep(0.1))
  while (status()[["memory"]][["used"]] == 0) Sys.sleep(0.05)
  launch_local(1L)
  test_null(call_mirai(m1)$data)
  while (status()[["memory"]][["used"]] > 0) Sys.sleep(0.05)
  qs <- status()[["memory"]]
  test_zero(qs[["used"]])
  test_true(qs[["peak"]] > 0)
  test_equal(qs[["capacity"]], 1)
  test_false(daemons(0L))
  # Cancel clears used bytes; peak still reflects prior occupancy.
  test_true(daemons(url = local_url(), memory = 1))
  m <- mirai(Sys.sleep(0.1))
  while (status()[["memory"]][["used"]] == 0) Sys.sleep(0.05)
  test_true(stop_mirai(m))
  while (status()[["memory"]][["used"]] > 0) Sys.sleep(0.05)
  qs <- status()[["memory"]]
  test_zero(qs[["used"]])
  test_true(qs[["peak"]] > 0)
  test_false(daemons(0L))
  # mirai_map dispatch applies the memory gate per task
  test_true(daemons(1, memory = 1))
  test_true(all(mirai_map(1:4, function(x) x + 1L)[.flat] == 2:5))
  test_false(daemons(0L))
}
# try_mirai non-blocking submission tests
connection && NOT_CRAN && {
  # try_mirai returns mirai when dispatcher = FALSE (no gate to consult)
  test_true(daemons(1, dispatcher = FALSE))
  m_nd <- try_mirai(1L + 1L)
  test_class("mirai", m_nd)
  test_equal(collect_mirai(m_nd), 2L)
  test_false(daemons(0L))
  # try_mirai returns mirai when memory unset
  test_true(daemons(1))
  m_unb <- try_mirai(2L + 2L)
  test_class("mirai", m_unb)
  test_equal(collect_mirai(m_unb), 4L)
  # mixed mirai() and try_mirai() interleaved
  m_a <- mirai(3L + 4L)
  m_b <- try_mirai(5L + 6L)
  test_class("mirai", m_a)
  test_class("mirai", m_b)
  test_equal(collect_mirai(m_a), 7L)
  test_equal(collect_mirai(m_b), 11L)
  # symbol-resolution branch via try_mirai
  qexpr <- quote(7L * 8L)
  m_sym <- try_mirai(qexpr)
  test_class("mirai", m_sym)
  test_equal(collect_mirai(m_sym), 56L)
  test_false(daemons(0L))
  # Memory gate: try_mirai is non-blocking. Saturate via a URL with no
  # daemon connected so accumulation is deterministic (no race against a
  # daemon draining the queue) and no caller-side blocking is needed.
  test_true(daemons(url = local_url(), memory = 0.01))
  big <- runif(2000L)
  # Empty queue — try_mirai returns a mirai
  m1 <- try_mirai(NULL, .args = list(big = big))
  test_class("mirai", m1)
  while (info()[["awaiting"]] < 1L) Sys.sleep(0.05)
  # Saturated queue — try_mirai returns NULL with no wall-clock blocking
  t0 <- Sys.time()
  m_rej <- try_mirai(NULL, .args = list(big = big))
  test_null(m_rej)
  test_true(as.numeric(Sys.time() - t0, units = "secs") < 0.05)
  test_true(info()[["awaiting"]] >= 1L)
  # 100 repeated rejections complete well under blocking-submit threshold
  t0 <- Sys.time()
  for (i in seq_len(100L)) test_null(try_mirai(NULL, .args = list(big = big)))
  test_true(as.numeric(Sys.time() - t0, units = "secs") < 1)
  # stop_mirai on rejected NULL is a silent no-op (returns FALSE)
  test_false(stop_mirai(NULL))
  # Connect a daemon, queue drains, try_mirai succeeds again
  launch_local(1L)
  test_null(call_mirai(m1)$data)
  while (info()[["awaiting"]] > 0L) Sys.sleep(0.05)
  m_ok <- try_mirai(1L + 1L)
  test_class("mirai", m_ok)
  test_equal(collect_mirai(m_ok), 2L)
  test_false(daemons(0L))
  # No RNG advance on rejection — same no-daemon-URL trick to saturate
  test_true(daemons(url = local_url(), memory = 0.01, seed = 42L))
  big <- runif(2000L)
  m1 <- try_mirai(NULL, .args = list(big = big))
  test_class("mirai", m1)
  while (info()[["awaiting"]] < 1L) Sys.sleep(0.05)
  stream_before <- nextget("stream")
  for (i in seq_len(5L)) test_null(try_mirai(NULL, .args = list(big = big)))
  test_identical(nextget("stream"), stream_before)
  launch_local(1L)
  test_null(call_mirai(m1)$data)
  test_false(daemons(0L))
}
# promises tests
connection && requireNamespace("promises", quietly = TRUE) && NOT_CRAN && {
  test_true(daemons(1, notused = "wrongtype"))
  test_true(grepl("://", launch_remote(1L), fixed = TRUE))
  test_true(promises::is.promise(p1 <- promises::as.promise(mirai("completed"))))
  test_true(promises::is.promise(p2 <- promises::`%...>%`(mirai(Sys.sleep(0.1)), identity())))
  test_true(promises::is.promise(p3 <- promises::as.promise(call_mirai(mirai("completed")))))
  test_true(promises::is.promise(promises::then(mirai(stop()), identity, function(x) test_true(inherits(x, "simpleError")))))
  nanonext::run_event_loop(1000L)
  test_true(promises::is.promise(promises::then(mirai(Sys.sleep(0.1), .timeout = 10), identity, function(x) test_true(inherits(x, "simpleError")))))
  nanonext::run_event_loop(1000L)
  test_true(promises::is.promise(promises::then(call_mirai(mirai(stop())), identity, function(x) test_true(inherits(x, "simpleError")))))
  nanonext::run_event_loop(1000L)
  test_true(promises::is.promise(promises::then(call_mirai(mirai(Sys.sleep(0.1), .timeout = 10)), identity, function(x) test_true(inherits(x, "simpleError")))))
  nanonext::run_event_loop(1000L)
  test_zero(mirai_map(0:1, function(x) x, .promise = identity)[][[1L]])
  mat <- matrix(1:4, nrow = 2L)
  dimnames(mat) <- list(c("a", "b"), c("y", "x"))
  test_true(is_mirai_map(mp <- mirai_map(mat, function(x, y) x - y, .promise = list(identity))))
  test_true(promises::is.promise(promises::as.promise(mp)))
  test_true(all(mp[.flat, .stop] == 2L))
  test_identical(names(mp[]), c("a", "b"))
  test_class("errorValue", mirai_map(1, function(x) stop(x), .promise = list(identity, identity))[][[1L]])
  nanonext::run_event_loop(1000L)
  test_false(daemons(NULL))
}
# mirai daemon limits tests
connection && NOT_CRAN && {
  sock <- nanonext::socket("req", listen = url <- local_url())
  test_equal(daemon(url, dispatcher = FALSE, autoexit = FALSE, output = TRUE, walltime = 500), 2L)
  test_equal(daemon(url, dispatcher = FALSE, autoexit = FALSE, output = TRUE, idletime = 100), 1L)
  close(sock)
  test_true(daemons(1, cleanup = FALSE, maxtasks = 2L))
  test_true(daemons_set("default"))
  test_equal(mirai(1)[], mirai(1)[])
  m <- mirai(0L)
  while ({ res <- info(); res[["connections"]] > 0L || res[["awaiting"]] != 1L }) Sys.sleep(0.05)
  test_zero(res[["connections"]])
  test_equal(res[["awaiting"]], 1L)
  test_equal(launch_local(1, idletime = 5000L, walltime = 500L), 1L)
  test_zero(m[])
  while (info()[["connections"]] > 0L) Sys.sleep(0.05)
  res <- info()
  test_zero(res[["connections"]])
  test_equal(res[["cumulative"]], 2L)
  test_false(daemons(0))
  test_true(daemons(1, dispatcher = FALSE, maxtasks = 1L))
  test_zero(mirai(0L)[])
  while (info()[["connections"]] > 0L) Sys.sleep(0.05)
  test_zero(info()[["connections"]])
  test_equal(launch_local(1, idletime = 200L, walltime = 1000L), 1L)
  test_zero(mirai(0)[])
  while (info()[["connections"]] > 0L) Sys.sleep(0.05)
  res <- info()
  test_zero(res[["connections"]])
  test_true(is.na(res[["cumulative"]]))
  test_false(daemons(0))
}
# mirai cancellation tests
connection && NOT_CRAN && {
  Sys.unsetenv("R_DEFAULT_PACKAGES")
  test_true(daemons(1, dispatcher = TRUE, cleanup = FALSE))
  m1 <- mirai({ Sys.sleep(1); res <<- "m1 done" })
  m2 <- mirai({ Sys.sleep(1); res <<- "m2 done" })
  Sys.sleep(0.1)
  test_true(stop_mirai(m2))
  test_true(stop_mirai(m1))
  test_true(m2$data >= 20L)
  test_true(m1$data >= 20L)
  test_class("errorValue", mirai(res)[])
  m <- mirai_map(1:10, function(x) { Sys.sleep(2); y <<- TRUE })
  Sys.sleep(0.1)
  s <- stop_mirai(m)
  test_true(all(m[] >= 20L))
  test_class("errorValue", mirai(y)[])
  test_identical(s, !logical(10L))
  test_equal(info()[["connections"]], 1L)
  test_equal(length(nextget("url")), 1L)
  test_class("miraiLaunchCmd", launch_remote(1))
  for (i in 1:25) {
    m <- mirai_map(1:5, function(x) { Sys.sleep(0.01); stop("error") })
    tryCatch(m[.stop], error = identity)
  }
  test_equal(info()[["connections"]], 1L)
  # instantly-erroring tasks further stress the cancellation timing window
  for (i in 1:50) {
    m <- mirai_map(1:5, function(x) stop("error"))
    tryCatch(m[.stop], error = identity)
  }
  test_equal(info()[["connections"]], 1L)
  ns <- getNamespace("mirai")
  original_cli <- mock_binding(ns, "cli_enabled", FALSE)
  mp <- mirai_map(30, Sys.sleep)
  stop_mirai(mp)
  test_error(mp[.stop], "In index")
  mp <- mirai_map(0L, function(x) signalCondition(structure(class = c("interrupt", "condition"), list())))
  test_error(mp[.stop], "Interrupted")
  restore_binding(ns, "cli_enabled", original_cli)
  if (original_cli) {
    mp <- mirai_map(30, Sys.sleep)
    stop_mirai(mp)
    err <- tryCatch(mp[.stop], error = identity)
    test_true(is.null(err$parent) || is.character(conditionMessage(err$parent)))
  }
  everywhere({ assign("lk", 0L, envir = globalenv()); lockBinding("lk", globalenv()) })
  e <- mirai(0L, lk = 1L, .timeout = 1000)[]
  if (is_mirai_error(e)) test_null(e$stack.trace) else test_equal(e, 5L)
  a <- mirai("alive", .timeout = 1000)[]
  if (!is_error_value(a)) test_equal(a, "alive")
  test_false(daemons(0))
}
# additional stress testing
connection && NOT_CRAN && {
  q <- vector(mode = "list", length = 10000L)
  Sys.setenv(R_DEFAULT_PACKAGES = "stats,utils")
  test_true(daemons(4))
  Sys.unsetenv("R_DEFAULT_PACKAGES")
  test_class("mirai_map", everywhere(a <<- FALSE))
  test_true(all(everywhere(a <<- TRUE)[.flat]))
  test_true(all(mirai_map(1:10, function(x) a)[.flat]))
  for (i in seq_len(10000L)) {q[[i]] <- mirai(1L); attr(q[[i]], "info") <- info()}
  test_equal(sum(unlist(collect_mirai(q))), 10000L)
  test_true(all(as.logical(lapply(lapply(q, attr, "info"), is.integer))))
  for (i in seq_len(10000L)) {q[[i]] <- mirai({Sys.sleep(0.001); rnorm(1)}); attr(q[[i]], "info") <- info()}
  test_equal(length(unique(unlist(collect_mirai(q)))), 10000L)
  test_true(all(as.logical(lapply(lapply(q, attr, "info"), is.integer))))
  test_equal(info()[["completed"]], 20018L)
  test_false(daemons(0))
}
# reproducible RNG tests
connection && NOT_CRAN && {
  test_true(daemons(2, seed = 1234L))
  test_equal(launch_local(), 1L)
  test_type("character", launch_remote())
  test_class("mirai_map", everywhere(TRUE, .min = 3L))
  m <- mirai_map(1:12, rnorm)[]
  m2 <- mirai_map(1:3, function(x) rnorm(1L) * y, y = 10)[]
  test_false(daemons(0))
  test_true(daemons(4, dispatcher = FALSE, seed = 1234L, .compute = "gpu"))
  with_daemons("gpu", {
    test_class("mirai_map", everywhere(TRUE))
    n <- mirai_map(1:12, rnorm)[]
    n2 <- mirai_map(1:3, function(x) rnorm(1L) * y, y = 10)[]
    test_false(daemons(NULL))
  })
  test_false(daemons_set("gpu"))
  test_identical(m, n)
  test_identical(m2, n2)
}
# dispatcher L'Ecuyer-CMRG C implementation tests
connection && NOT_CRAN && {
  oseed <- globalenv()[[".Random.seed"]]
  RNGkind("L'Ecuyer-CMRG")
  set.seed(1546L)
  ref <- vector("list", 5L)
  ref[[1L]] <- globalenv()[[".Random.seed"]]
  for (i in 2:5) ref[[i]] <- parallel::nextRNGStream(ref[[i - 1L]])
  `[[<-`(globalenv(), ".Random.seed", oseed)
  test_true(daemons(4, seed = 1546L))
  ds <- everywhere(globalenv()[[".Random.seed"]])[]
  for (i in seq_len(4L)) test_identical(ds[[i]][2:7], ref[[i + 1L]][2:7])
  test_false(daemons(0))
}
# OTel tests
connection && requireNamespace("otelsdk", quietly = TRUE) && NOT_CRAN && {
  record <- mirai:::with_otel_record({
    url <- local_url()
    purl <- nanonext::parse_url(url)
    test_true(daemons(url = url, dispatcher = FALSE))
    mp <- mirai_map(1:3, rnorm)
    m1 <- mirai(stop("error"))
    m2 <- mirai(getNamespace("rlang")$interrupt())
    test_equal(daemon(url = url, autoexit = FALSE, maxtasks = 5L, dispatcher = FALSE), 3L)
    test_true(is_error_value(m2[]))
    test_false(daemons(0))
  })
  traces <- record$traces
  test_equal(length(traces), 15L)
  test_true(startsWith(traces[[1L]]$name, "daemons set"))
  test_equal(traces[[1L]]$kind, "internal")
  test_equal(traces[[1L]]$attributes$server.address, purl[["path"]])
  test_equal(length(traces[[1L]]$attributes$server.port), 0L)
  test_equal(traces[[1L]]$attributes$network.transport, purl[["scheme"]])
  test_false(traces[[1L]]$attributes$mirai.dispatcher)
  test_equal(traces[[1L]]$attributes$mirai.compute, "default")
  test_equal(traces[[2L]]$name, "mirai")
  test_equal(traces[[2L]]$kind, "client")
  test_equal(traces[[2L]]$links[[1L]]$span_id, traces[[1L]]$span_id)
  test_true(traces[[3L]]$attributes$mirai.id > traces[[2L]]$attributes$mirai.id)
  test_equal(traces[[3L]]$parent, traces[[2L]]$parent)
  test_equal(traces[[4L]]$links[[1L]]$span_id, traces[[3L]]$links[[1L]]$span_id)
  test_equal(traces[[5L]]$name, "mirai_map")
  test_equal(traces[[5L]]$kind, "internal")
  test_equal(traces[[5L]]$links[[1L]]$span_id, traces[[1L]]$span_id)
  test_equal(traces[[5L]]$span_id, traces[[3L]]$parent)
  test_equal(traces[[5L]]$links[[1L]]$span_id, traces[[1L]]$span_id)
  test_equal(traces[[6L]]$name, "mirai")
  test_equal(traces[[6L]]$kind, "client")
  test_equal(traces[[6L]]$parent, record$traces[[5L]]$parent)
  test_equal(traces[[6L]]$links[[1L]]$span_id, traces[[1L]]$span_id)
  test_true(startsWith(traces[[8L]]$name, "daemon connect"))
  test_equal(traces[[8L]]$kind, "internal")
  test_equal(traces[[8L]]$attributes$server.address, purl[["path"]])
  test_equal(length(traces[[8L]]$attributes$server.port), 0L)
  test_equal(traces[[8L]]$attributes$network.transport, purl[["scheme"]])
  test_equal(traces[[9L]]$name, "daemon eval")
  test_equal(traces[[9L]]$kind, "server")
  test_equal(traces[[9L]]$parent, traces[[2L]]$span_id)
  test_equal(traces[[9L]]$links[[1L]]$span_id, traces[[8L]]$span_id)
  test_equal(traces[[12L]]$status, "error")
  test_equal(traces[[12L]]$description, "miraiError")
  test_equal(traces[[13L]]$status, "error")
  test_true(startsWith(traces[[13L]]$description, "mirai"))
  test_true(startsWith(traces[[14L]]$name, "daemon disconnect"))
  test_equal(traces[[14L]]$kind, "internal")
  test_equal(traces[[14L]]$attributes$server.address, purl[["path"]])
  test_equal(length(traces[[14L]]$attributes$server.port), 0L)
  test_equal(traces[[14L]]$attributes$network.transport, purl[["scheme"]])
  test_equal(traces[[14L]]$links[[1L]]$span_id, traces[[8L]]$span_id)
  test_true(startsWith(traces[[15L]]$name, "daemons reset"))
  test_equal(traces[[15L]]$kind, "internal")
  test_equal(traces[[15L]]$attributes$server.address, purl[["path"]])
  test_equal(length(traces[[15L]]$attributes$server.port), 0L)
  test_equal(traces[[15L]]$attributes$network.transport, purl[["scheme"]])
  test_false(traces[[15L]]$attributes$mirai.dispatcher)
  test_equal(traces[[15L]]$attributes$mirai.compute, "default")
}
# Posit Workbench tests
nzchar(Sys.getenv("RS_SERVER_ADDRESS")) || test_error(mirai:::posit_workbench_fetch("api/test"), "Posit Workbench")
requireNamespace("secretbase", quietly = TRUE) && requireNamespace("promises", quietly = TRUE) && {
  old_server <- Sys.getenv("RS_SERVER_ADDRESS")
  old_cookie <- Sys.getenv("RS_SESSION_RPC_COOKIE")
  Sys.setenv(RS_SERVER_ADDRESS = "http://127.0.0.1", RS_SESSION_RPC_COOKIE = "test_cookie")
  test_equal(mirai:::posit_workbench_url(), "http://127.0.0.1/api/launch_job")
  test_equal(mirai:::posit_workbench_headers()[["Cookie"]], "test_cookie")
  mock_cluster_json <- function(name = "k8s-cluster", image = "rstudio/r-base:latest", profile = "small")
    secretbase::jsonenc(list(
      result = list(clusters = list(list(
        name = name, type = "Kubernetes", defaultImage = image,
        resourceProfiles = list(list(name = profile))
      )))
    ))
  ns <- parent.env(getNamespace("mirai"))
  dot <- mirai:::.
  old_pwb <- dot[["pwb_cookie"]]
  original_ncurl <- mock_binding(ns, "ncurl", function(url, ...) list(
    status = 200L, data = mock_cluster_json()
  ))
  result <- mirai:::posit_workbench_data()
  test_type("character", result)
  decoded <- secretbase::jsondec(result)
  test_equal(decoded[["method"]], "launch_job")
  test_equal(decoded[["kwparams"]][["job"]][["cluster"]], "k8s-cluster")
  test_equal(decoded[["kwparams"]][["job"]][["resourceProfile"]], "small")
  test_equal(decoded[["kwparams"]][["job"]][["name"]], "mirai_daemon")
  test_equal(decoded[["kwparams"]][["job"]][["exe"]], "Rscript")
  test_equal(decoded[["kwparams"]][["job"]][["container"]][["image"]], "rstudio/r-base:latest")
  result2 <- mirai:::posit_workbench_data(rscript = "/usr/bin/Rscript")
  test_equal(secretbase::jsondec(result2)[["kwparams"]][["job"]][["exe"]], "/usr/bin/Rscript")
  decoded <- secretbase::jsondec(mirai:::posit_workbench_data(
    job_name = "analysis_42", cluster = "k8s-cluster", resource_profile = "small"
  ))
  test_equal(decoded[["kwparams"]][["job"]][["name"]], "analysis_42")
  test_equal(decoded[["kwparams"]][["job"]][["cluster"]], "k8s-cluster")
  test_equal(decoded[["kwparams"]][["job"]][["resourceProfile"]], "small")
  test_error(mirai:::posit_workbench_data(cluster = "no-such"), "cluster 'no-such' not found")
  test_error(mirai:::posit_workbench_data(resource_profile = "no-such"), "resource profile 'no-such' not found")
  decoded <- secretbase::jsondec(mirai:::posit_workbench_data(cpus = 4, memory = 8192))
  test_null(decoded[["kwparams"]][["job"]][["resourceProfile"]])
  test_equal(decoded[["kwparams"]][["job"]][["resources"]][["cpus"]], 4)
  test_equal(decoded[["kwparams"]][["job"]][["resources"]][["memory"]], 8192)
  test_equal(secretbase::jsondec(mirai:::posit_workbench_data(cpus = 2))[["kwparams"]][["job"]][["resources"]][["memory"]], 512)
  test_equal(secretbase::jsondec(mirai:::posit_workbench_data(memory = 2048))[["kwparams"]][["job"]][["resources"]][["cpus"]], 1)
  mock_rs <- new.env(parent = emptyenv())
  mock_rs[[".rs.api.viewer"]] <- function(url) {
    nanonext::ncurl_aio(url, headers = c(cookie = "mock_browser_cookie"), timeout = 5000L)
  }
  mock_rs[[".rs.api.executeCommand"]] <- function(...) invisible()
  attach(mock_rs, name = "tools:rstudio")
  ns[["ncurl"]] <- function(url, ...) list(status = 200L, data = "mock_api_response")
  result <- mirai:::posit_workbench_fetch("api/get_compute_envs")
  test_equal(result[["status"]], 200L)
  test_equal(result[["cookie"]], "mock_browser_cookie")
  test_equal(result[["data"]], "mock_api_response")
  dot[["pwb_cookie"]] <- NULL
  Sys.setenv(RS_SESSION_RPC_COOKIE = "env_cookie")
  test_equal(mirai:::posit_workbench_headers()[["X-RS-Session-Server-RPC-Cookie"]], "env_cookie")
  call_count <- 0L
  ns[["ncurl"]] <- function(url, ...) {
    call_count <<- call_count + 1L
    if (call_count == 1L) list(status = 503L, data = NULL)
    else list(status = 200L, data = mock_cluster_json("cluster1", "image:latest", "default"))
  }
  result <- mirai:::posit_workbench_data()
  test_type("character", result)
  test_equal(dot[["pwb_cookie"]], "mock_browser_cookie")
  test_equal(mirai:::posit_workbench_headers()[["Cookie"]], "mock_browser_cookie")
  dot[["pwb_cookie"]] <- NULL
  ns[["ncurl"]] <- function(url, ...) list(
    status = 200L, data = mock_cluster_json("cluster2", "image:v2", "large")
  )
  result <- mirai:::posit_workbench_data()
  test_type("character", result)
  test_null(dot[["pwb_cookie"]])
  test_equal(mirai:::posit_workbench_headers()[["Cookie"]], "env_cookie")
  dot[["pwb_cookie"]] <- old_pwb
  restore_binding(ns, "ncurl", original_ncurl)
  detach("tools:rstudio")
  if (nzchar(old_server)) Sys.setenv(RS_SERVER_ADDRESS = old_server) else Sys.unsetenv("RS_SERVER_ADDRESS")
  if (nzchar(old_cookie)) Sys.setenv(RS_SESSION_RPC_COOKIE = old_cookie) else Sys.unsetenv("RS_SESSION_RPC_COOKIE")
  test_type("character", mirai:::posit_workbench_url())
  test_type("character", mirai:::posit_workbench_headers())
  nzchar(mirai:::posit_workbench_headers()[["Cookie"]]) || test_error(mirai:::posit_workbench_data(), "Posit Workbench")
}
# render_executor() - evaluate a function call on a daemon
connection && NOT_CRAN && {
  daemons(1L, .compute = "re", cleanup = FALSE)
  test_equal(mirai:::render_executor(sum, 1:10, profile = "re"), 55L)
  test_equal(mirai:::render_executor(sum, 1:10, 11:20, profile = "re"), 210L)
  # state persists when fun assigns into the daemon's global env
  test_true(mirai:::render_executor(function(x) {assign("re_state", x, envir = globalenv()); TRUE}, 7L, profile = "re"))
  test_equal(mirai:::render_executor(function() get0("re_state", envir = globalenv()), profile = "re"), 7L)
  # the host session is isolated from the daemon's state
  test_false(exists("re_state"))
  # an unset compute profile errors informatively
  test_error(mirai:::render_executor(sum, 1L, profile = "ghost"), "No daemons set for the 'ghost' compute profile")
  # the executor raises a daemon-side error with its original condition class
  e <- tryCatch(
    mirai:::render_executor(function() stop(errorCondition("custom boom", class = "my_error")), profile = "re"),
    error = identity
  )
  test_true(inherits(e, "my_error"))
  test_equal(conditionMessage(e), "custom boom")
  test_false(daemons(0L, .compute = "re"))
}
# register_render() - registration and feature detection
renderer_support <- function() {
  requireNamespace("knitr", quietly = TRUE) &&
    is.function(get0("eng_r_remote", envir = asNamespace("knitr"), inherits = FALSE)) ||
    requireNamespace("litedown", quietly = TRUE) &&
      is.function(get0("record_remote", envir = asNamespace("litedown"), inherits = FALSE))
}
connection && NOT_CRAN && {
  # mock base::requireNamespace() to simulate no supporting renderer installed
  bns <- getNamespace("base")
  orig_rn <- bns[["requireNamespace"]]
  unlockBinding("requireNamespace", bns)
  bns[["requireNamespace"]] <- function(package, ..., quietly = FALSE) {
    if (package %in% c("knitr", "litedown")) FALSE else orig_rn(package, ..., quietly = quietly)
  }
  e <- tryCatch(register_render(), error = identity)
  bns[["requireNamespace"]] <- orig_rn
  lockBinding("requireNamespace", bns)
  test_error(e, "supports chunk routing")
}
connection && NOT_CRAN &&
  requireNamespace("litedown", quietly = TRUE) &&
  is.function(get0("record_remote", envir = asNamespace("litedown"), inherits = FALSE)) && {
  get_warnings <- function(expr) {
    w <- NULL
    withCallingHandlers(expr, warning = function(x) {w <<- c(w, conditionMessage(x)); invokeRestart("muffleWarning")})
    w
  }
  # mock base::get0() to simulate an installed-but-too-old knitr: warns, no error
  bns <- getNamespace("base")
  orig_g0 <- bns[["get0"]]
  unlockBinding("get0", bns)
  bns[["get0"]] <- function(x, envir = as.environment(-1L), mode = "any", inherits = TRUE, ifnotfound = NULL) {
    if (x == "eng_r_remote") return(NULL)
    orig_g0(x, envir = envir, mode = mode, inherits = inherits, ifnotfound = ifnotfound)
  }
  w <- get_warnings(register_render())
  bns[["get0"]] <- orig_g0
  lockBinding("get0", bns)
  test_true(any(grepl("knitr does not support chunk routing", w, fixed = TRUE)))
  test_identical(getOption("compute.executor"), mirai:::render_executor)
  # warns when overwriting an existing executor registration
  options(compute.executor = function(...) NULL)
  w <- get_warnings(register_render())
  test_true(any(grepl("overwriting an existing 'compute.executor' registration", w, fixed = TRUE)))
  test_identical(getOption("compute.executor"), mirai:::render_executor)
  options(compute.executor = NULL)
  test_null(getOption("compute.executor"))
}
# check_single_daemon() - warn once per profile for multi-daemon setups
connection && NOT_CRAN && renderer_support() && {
  get_warning <- function(expr) {
    w <- NULL
    withCallingHandlers(expr, warning = function(x) {w <<- conditionMessage(x); invokeRestart("muffleWarning")})
    w
  }
  register_render()
  # a multi-daemon profile warns once, then stays silent
  daemons(2L, .compute = "cs", cleanup = FALSE)
  test_true(grepl("has 2 daemons", get_warning(mirai:::check_single_daemon("cs")), fixed = TRUE))
  test_null(get_warning(mirai:::check_single_daemon("cs")))
  # re-registration re-warns
  register_render()
  test_true(grepl("has 2 daemons", get_warning(mirai:::check_single_daemon("cs")), fixed = TRUE))
  test_false(daemons(0L, .compute = "cs"))
  # a single-daemon profile stays silent
  daemons(1L, .compute = "cs1", cleanup = FALSE)
  test_null(get_warning(mirai:::check_single_daemon("cs1")))
  test_false(daemons(0L, .compute = "cs1"))
  # a sync profile stays silent
  daemons(sync = TRUE, .compute = "css")
  test_null(get_warning(mirai:::check_single_daemon("css")))
  test_false(daemons(0L, .compute = "css"))
  # a zero-connection profile stays silent and unchecked
  daemons(url = local_url(), .compute = "csz")
  test_null(get_warning(mirai:::check_single_daemon("csz")))
  test_null(mirai:::checked[["csz"]])
  test_false(daemons(0L, .compute = "csz"))
  options(compute.executor = NULL)
  test_null(getOption("compute.executor"))
}
# check_daemon_namespace() - probe for the renderer package on the daemon
connection && NOT_CRAN && renderer_support() && {
  daemons(1L, .compute = "cn", cleanup = FALSE)
  register_render()
  # an absent namespace errors informatively
  test_error(
    mirai:::check_daemon_namespace("nonsensepkg", "cn"),
    "does not have the 'nonsensepkg' package installed"
  )
  # an installed namespace passes and caches the probe
  test_null(mirai:::probed[["cn\rnanonext"]])
  mirai:::check_daemon_namespace("nanonext", "cn")
  test_true(mirai:::probed[["cn\rnanonext"]])
  # re-registration re-probes
  register_render()
  test_null(mirai:::probed[["cn\rnanonext"]])
  mirai:::check_daemon_namespace("nanonext", "cn")
  test_true(mirai:::probed[["cn\rnanonext"]])
  # render_executor() skips the probe for primitives and globalenv functions
  n0 <- length(ls(mirai:::probed))
  test_equal(mirai:::render_executor(sum, 1:10, profile = "cn"), 55L)
  test_equal(mirai:::render_executor(function() 42L, profile = "cn"), 42L)
  test_equal(length(ls(mirai:::probed)), n0)
  test_false(daemons(0L, .compute = "cn"))
  options(compute.executor = NULL)
  test_null(getOption("compute.executor"))
}
# register_render() - evaluate knitr chunks on daemons
connection && NOT_CRAN &&
  requireNamespace("knitr", quietly = TRUE) &&
  requireNamespace("evaluate", quietly = TRUE) &&
  is.function(get0("eng_r_remote", envir = asNamespace("knitr"), inherits = FALSE)) && {
  knit_chunk <- function(code, options = character()) {
    opts <- if (length(options)) paste0("#| ", options, "\n", collapse = "") else ""
    knitr::knit(text = sprintf("```{r}\n%s%s\n```\n", opts, code), quiet = TRUE)
  }
  hostpid <- Sys.getpid()
  register_render()
  # untagged chunk evaluates in the host session
  test_true(grepl("TRUE", knit_chunk(sprintf("Sys.getpid() == %dL", hostpid)), fixed = TRUE))
  # a chunk tagged with a profile that has no daemons errors informatively
  test_error(knit_chunk("1L", "compute: ghost"), "No daemons set for the 'ghost' compute profile")
  daemons(1L, .compute = "kn", cleanup = FALSE)
  # a routed chunk evaluates in a separate process
  test_true(grepl("FALSE", knit_chunk(sprintf("Sys.getpid() == %dL", hostpid), "compute: kn"), fixed = TRUE))
  # chunks on the same profile share state sequentially (cleanup = FALSE)
  invisible(knit_chunk("kn_state <- 41L", "compute: kn"))
  test_true(grepl("42", knit_chunk("kn_state + 1L", "compute: kn"), fixed = TRUE))
  # the host session is isolated from the daemon's state
  test_true(grepl("FALSE", knit_chunk("exists('kn_state')"), fixed = TRUE))
  # a routed error: false chunk aborts the render
  test_error(knit_chunk("stop('boom')", c("compute: kn", "error: false")), "boom")
  # figures recorded on the daemon are saved by the host plot hook
  figpath <- file.path(tempdir(), "knfig-")
  invisible(knit_chunk("plot(1:10)", c("compute: kn", sprintf("fig.path: '%s'", figpath), "label: knplot")))
  test_true(length(Sys.glob(paste0(figpath, "*.png"))) > 0L)
  unlink(Sys.glob(paste0(figpath, "*.png")))
  # a knit_asis object carrying knit_meta round-trips through a routed chunk
  invisible(knit_chunk(
    "structure('meta content', class = 'knit_asis', knit_meta = list(structure(list(name = 'fake-dep', version = '1.0', src = list(file = tempdir()), stylesheet = 'x.css'), class = 'html_dependency')))",
    "compute: kn"
  ))
  test_true(any(vapply(knitr::knit_meta(), function(x) identical(x$name, "fake-dep"), logical(1))))
  test_false(daemons(0L, .compute = "kn"))
  options(compute.executor = NULL)
  test_null(getOption("compute.executor"))
}
# register_render() - evaluate litedown chunks on daemons
connection && NOT_CRAN &&
  requireNamespace("litedown", quietly = TRUE) &&
  is.function(get0("record_remote", envir = asNamespace("litedown"), inherits = FALSE)) && {
  fuse_chunk <- function(code, options = character()) {
    opts <- if (length(options)) paste0("#| ", options, "\n", collapse = "") else ""
    paste(litedown::fuse(text = sprintf("```{r}\n%s%s\n```\n", opts, code), output = "markdown"), collapse = "\n")
  }
  hostpid <- Sys.getpid()
  register_render()
  # untagged chunk evaluates in the host session
  test_true(grepl("TRUE", fuse_chunk(sprintf("Sys.getpid() == %dL", hostpid)), fixed = TRUE))
  # a chunk tagged with a profile that has no daemons errors informatively
  test_error(fuse_chunk("1L", "compute: ghost"), "No daemons set for the 'ghost' compute profile")
  daemons(1L, .compute = "ld", cleanup = FALSE)
  # a routed chunk evaluates in a separate process
  test_true(grepl("FALSE", fuse_chunk(sprintf("Sys.getpid() == %dL", hostpid), "compute: ld"), fixed = TRUE))
  # chunks on the same profile share state sequentially (cleanup = FALSE)
  invisible(fuse_chunk("ld_state <- 41L", "compute: ld"))
  test_true(grepl("42", fuse_chunk("ld_state + 1L", "compute: ld"), fixed = TRUE))
  # the host session is isolated from the daemon's state
  test_true(grepl("FALSE", fuse_chunk("exists('ld_state')"), fixed = TRUE))
  # figures recorded on the daemon are written to the host figure directory
  figpath <- file.path(tempdir(), "fig-")
  invisible(fuse_chunk("plot(1:10)", c("compute: ld", sprintf("fig.path: '%s'", figpath))))
  test_true(length(Sys.glob(paste0(figpath, "*.png"))) > 0L)
  unlink(Sys.glob(paste0(figpath, "*.png")))
  test_false(daemons(0L, .compute = "ld"))
  options(compute.executor = NULL)
  test_null(getOption("compute.executor"))
}
test_false(daemons(0))
Sys.sleep(1L)
