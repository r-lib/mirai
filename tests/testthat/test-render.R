renderer_support <- function() {
  requireNamespace("knitr", quietly = TRUE) &&
    is.function(get0("eng_r_remote", envir = asNamespace("knitr"), inherits = FALSE)) ||
    requireNamespace("litedown", quietly = TRUE) &&
      is.function(get0("record_remote", envir = asNamespace("litedown"), inherits = FALSE))
}

get_warnings <- function(expr) {
  warnings <- NULL
  withCallingHandlers(expr, warning = function(x) {
    warnings <<- c(warnings, conditionMessage(x))
    invokeRestart("muffleWarning")
  })
  warnings
}

get_warning <- function(expr) {
  warning <- NULL
  withCallingHandlers(expr, warning = function(x) {
    warning <<- conditionMessage(x)
    invokeRestart("muffleWarning")
  })
  warning
}

strip_knitr_check_error <- function(lines) {
  rules <- grep("^~+$", lines)
  if (length(rules) >= 2L) {
    lines <- lines[seq_len(rules[[1L]] - 1L)]
  }
  lines
}

test_that("render_profile validates raw compute options", {
  expect_null(mirai:::render_profile(NULL))
  expect_null(mirai:::render_profile(TRUE))
  expect_identical(mirai:::render_profile("gpu"), "gpu")
  expect_snapshot(mirai:::render_executor(identity, profile = FALSE), error = TRUE)
  expect_snapshot(mirai:::render_executor(identity, profile = 123), error = TRUE)
  expect_snapshot(mirai:::render_executor(identity, profile = NA), error = TRUE)
})

test_that("render_executor evaluates function calls on a daemon", {
  skip_unless_extended_connection()

  setup <- daemons(1L, .compute = "re", cleanup = FALSE)
  on.exit(if (daemons_set("re")) daemons(0L, .compute = "re"), add = TRUE)
  expect_setup_true(setup)

  expect_equal(mirai:::render_executor(sum, 1:10, profile = "re"), 55L)
  expect_equal(mirai:::render_executor(sum, 1:10, 11:20, profile = "re"), 210L)
  expect_true(mirai:::render_executor(
    function(x) {
      assign("re_state", x, envir = globalenv())
      TRUE
    },
    7L,
    profile = "re"
  ))
  expect_equal(
    mirai:::render_executor(function() get0("re_state", envir = globalenv()), profile = "re"),
    7L
  )
  expect_false(exists("re_state"))
  expect_snapshot(mirai:::render_executor(sum, 1L, profile = "ghost"), error = TRUE)

  e <- tryCatch(
    mirai:::render_executor(
      function() stop(errorCondition("custom boom", class = "my_error")),
      profile = "re"
    ),
    error = identity
  )
  expect_true(inherits(e, "my_error"))
  expect_equal(conditionMessage(e), "custom boom")
  expect_false(daemons(0L, .compute = "re"))
})

test_that("register_render requires a supporting renderer", {
  skip_unless_extended_connection()

  bns <- getNamespace("base")
  original <- bns[["requireNamespace"]]
  original_require_namespace <- mock_binding(
    bns,
    "requireNamespace",
    function(package, ..., quietly = FALSE) {
      if (package %in% c("knitr", "litedown")) {
        FALSE
      } else {
        original(package, ..., quietly = quietly)
      }
    }
  )
  on.exit(restore_binding(bns, "requireNamespace", original_require_namespace), add = TRUE)

  expect_snapshot(register_render(), error = TRUE)
})

test_that("register_render detects renderer support and existing registrations", {
  skip_unless_extended_connection()
  skip_if_not_installed("knitr")
  skip_if_not_installed("litedown")
  skip_if_not(
    is.function(get0("record_remote", envir = asNamespace("litedown"), inherits = FALSE)),
    "Installed litedown does not support chunk routing"
  )
  original_executor <- getOption("compute.executor")
  on.exit(options(compute.executor = original_executor), add = TRUE)

  bns <- getNamespace("base")
  original <- bns[["get0"]]
  unsupported <- "eng_r_remote"
  original_get0 <- mock_binding(
    bns,
    "get0",
    function(x, envir = as.environment(-1L), mode = "any", inherits = TRUE, ifnotfound = NULL) {
      if (x == unsupported) {
        return(NULL)
      }
      original(x, envir = envir, mode = mode, inherits = inherits, ifnotfound = ifnotfound)
    }
  )
  on.exit(restore_binding(bns, "get0", original_get0), add = TRUE)

  warnings <- get_warnings(register_render())
  expect_true(any(grepl("knitr does not support chunk routing", warnings, fixed = TRUE)))
  expect_identical(getOption("compute.executor"), mirai:::render_executor)

  options(compute.executor = function(...) NULL)
  warnings <- get_warnings(register_render())
  expect_true(any(grepl(
    "overwriting an existing 'compute.executor' registration",
    warnings,
    fixed = TRUE
  )))
  expect_identical(getOption("compute.executor"), mirai:::render_executor)

  unsupported <- "record_remote"
  warnings <- get_warnings(register_render())
  expect_true(any(grepl("litedown does not support chunk routing", warnings, fixed = TRUE)))
  options(compute.executor = NULL)
  expect_null(getOption("compute.executor"))
})

test_that("check_single_daemon warns once for multi-daemon profiles", {
  skip_unless_extended_connection()
  skip_if_not(renderer_support(), "No installed renderer supports chunk routing")
  original_executor <- getOption("compute.executor")
  on.exit(options(compute.executor = original_executor), add = TRUE)
  register_render()

  setup <- daemons(2L, .compute = "cs", cleanup = FALSE)
  on.exit(if (daemons_set("cs")) daemons(0L, .compute = "cs"), add = TRUE)
  expect_setup_true(setup)
  expect_true(grepl("has 2 daemons", get_warning(mirai:::check_single_daemon("cs")), fixed = TRUE))
  expect_null(get_warning(mirai:::check_single_daemon("cs")))

  register_render()
  expect_true(grepl("has 2 daemons", get_warning(mirai:::check_single_daemon("cs")), fixed = TRUE))
  expect_false(daemons(0L, .compute = "cs"))

  setup <- daemons(1L, .compute = "cs1", cleanup = FALSE)
  on.exit(if (daemons_set("cs1")) daemons(0L, .compute = "cs1"), add = TRUE)
  expect_setup_true(setup)
  expect_null(get_warning(mirai:::check_single_daemon("cs1")))
  expect_false(daemons(0L, .compute = "cs1"))

  daemons(sync = TRUE, .compute = "css")
  on.exit(if (daemons_set("css")) daemons(0L, .compute = "css"), add = TRUE)
  expect_null(get_warning(mirai:::check_single_daemon("css")))
  expect_false(daemons(0L, .compute = "css"))

  daemons(sync = TRUE)
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)
  expect_null(get_warning(mirai:::check_single_daemon(NULL)))
  expect_false(daemons(0L))

  daemons(url = local_url(), .compute = "csz")
  on.exit(if (daemons_set("csz")) daemons(0L, .compute = "csz"), add = TRUE)
  expect_null(get_warning(mirai:::check_single_daemon("csz")))
  expect_null(mirai:::checked[["csz"]])
  expect_false(daemons(0L, .compute = "csz"))

  options(compute.executor = NULL)
  expect_null(getOption("compute.executor"))
})

test_that("check_daemon_namespace probes and caches renderer availability", {
  skip_unless_extended_connection()
  skip_if_not(renderer_support(), "No installed renderer supports chunk routing")
  original_executor <- getOption("compute.executor")
  on.exit(options(compute.executor = original_executor), add = TRUE)

  setup <- daemons(1L, .compute = "cn", cleanup = FALSE)
  on.exit(if (daemons_set("cn")) daemons(0L, .compute = "cn"), add = TRUE)
  expect_setup_true(setup)
  register_render()

  expect_snapshot(mirai:::check_daemon_namespace("nonsensepkg", "cn"), error = TRUE)
  expect_null(mirai:::probed[["cn\rnanonext"]])
  mirai:::check_daemon_namespace("nanonext", "cn")
  expect_true(mirai:::probed[["cn\rnanonext"]])

  register_render()
  expect_null(mirai:::probed[["cn\rnanonext"]])
  mirai:::check_daemon_namespace("nanonext", "cn")
  expect_true(mirai:::probed[["cn\rnanonext"]])

  n0 <- length(ls(mirai:::probed))
  expect_equal(mirai:::render_executor(sum, 1:10, profile = "cn"), 55L)
  expect_equal(mirai:::render_executor(function() 42L, profile = "cn"), 42L)
  expect_equal(length(ls(mirai:::probed)), n0)
  expect_false(daemons(0L, .compute = "cn"))

  setup <- daemons(1L, cleanup = FALSE)
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)
  expect_setup_true(setup)
  expect_snapshot(mirai:::check_daemon_namespace("nonsensepkg", NULL), error = TRUE)
  mirai:::check_daemon_namespace("nanonext", NULL)
  expect_true(mirai:::probed[["default\rnanonext"]])
  expect_false(daemons(0L))

  options(compute.executor = NULL)
  expect_null(getOption("compute.executor"))
})

test_that("register_render routes knitr chunks to daemons", {
  skip_unless_extended_connection()
  skip_if_not_installed("knitr")
  skip_if_not(
    is.function(get0("eng_r_remote", envir = asNamespace("knitr"), inherits = FALSE)),
    "Installed knitr does not support chunk routing"
  )
  original_executor <- getOption("compute.executor")
  on.exit(options(compute.executor = original_executor), add = TRUE)

  knit_chunk <- function(code, options = character()) {
    opts <- if (length(options)) paste0("#| ", options, "\n", collapse = "") else ""
    knitr::knit(text = sprintf("```{r}\n%s%s\n```\n", opts, code), quiet = TRUE)
  }
  hostpid <- Sys.getpid()
  register_render()

  expect_match(knit_chunk(sprintf("Sys.getpid() == %dL", hostpid)), "TRUE", fixed = TRUE)
  expect_snapshot(
    knit_chunk("1L", "compute: ghost"),
    error = TRUE,
    transform = strip_knitr_check_error
  )

  setup <- daemons(1L, .compute = "kn", cleanup = FALSE)
  on.exit(if (daemons_set("kn")) daemons(0L, .compute = "kn"), add = TRUE)
  expect_setup_true(setup)
  expect_match(
    knit_chunk(sprintf("Sys.getpid() == %dL", hostpid), "compute: kn"),
    "FALSE",
    fixed = TRUE
  )

  invisible(knit_chunk("kn_state <- 41L", "compute: kn"))
  expect_match(knit_chunk("kn_state + 1L", "compute: kn"), "42", fixed = TRUE)
  expect_match(knit_chunk("exists('kn_state')"), "FALSE", fixed = TRUE)
  expect_snapshot(
    knit_chunk("stop('boom')", c("compute: kn", "error: false")),
    error = TRUE,
    transform = strip_knitr_check_error
  )

  figpath <- file.path(tempdir(), "knfig-")
  on.exit(unlink(Sys.glob(paste0(figpath, "*.png"))), add = TRUE)
  invisible(knit_chunk(
    "plot(1:10)",
    c("compute: kn", sprintf("fig.path: '%s'", figpath), "label: knplot")
  ))
  expect_true(length(Sys.glob(paste0(figpath, "*.png"))) > 0L)
  unlink(Sys.glob(paste0(figpath, "*.png")))

  invisible(knit_chunk(
    "structure('meta content', class = 'knit_asis', knit_meta = list(structure(list(name = 'fake-dep', version = '1.0', src = list(file = tempdir()), stylesheet = 'x.css'), class = 'html_dependency')))",
    "compute: kn"
  ))
  expect_true(any(vapply(
    knitr::knit_meta(),
    function(x) identical(x$name, "fake-dep"),
    logical(1)
  )))
  expect_false(daemons(0L, .compute = "kn"))

  options(compute.executor = NULL)
  expect_null(getOption("compute.executor"))
})

test_that("register_render routes litedown chunks to daemons", {
  skip_unless_extended_connection()
  skip_if_not_installed("litedown")
  skip_if_not(
    is.function(get0("record_remote", envir = asNamespace("litedown"), inherits = FALSE)),
    "Installed litedown does not support chunk routing"
  )
  original_executor <- getOption("compute.executor")
  on.exit(options(compute.executor = original_executor), add = TRUE)

  fuse_chunk <- function(code, options = character()) {
    opts <- if (length(options)) paste0("#| ", options, "\n", collapse = "") else ""
    paste(
      litedown::fuse(text = sprintf("```{r}\n%s%s\n```\n", opts, code), output = "markdown"),
      collapse = "\n"
    )
  }
  hostpid <- Sys.getpid()
  register_render()

  expect_match(fuse_chunk(sprintf("Sys.getpid() == %dL", hostpid)), "TRUE", fixed = TRUE)
  expect_snapshot(fuse_chunk("1L", "compute: ghost"), error = TRUE)

  setup <- daemons(1L, .compute = "ld", cleanup = FALSE)
  on.exit(if (daemons_set("ld")) daemons(0L, .compute = "ld"), add = TRUE)
  expect_setup_true(setup)
  expect_match(
    fuse_chunk(sprintf("Sys.getpid() == %dL", hostpid), "compute: ld"),
    "FALSE",
    fixed = TRUE
  )

  invisible(fuse_chunk("ld_state <- 41L", "compute: ld"))
  expect_match(fuse_chunk("ld_state + 1L", "compute: ld"), "42", fixed = TRUE)
  expect_match(fuse_chunk("exists('ld_state')"), "FALSE", fixed = TRUE)

  figpath <- file.path(tempdir(), "fig-")
  on.exit(unlink(Sys.glob(paste0(figpath, "*.png"))), add = TRUE)
  invisible(fuse_chunk("plot(1:10)", c("compute: ld", sprintf("fig.path: '%s'", figpath))))
  expect_true(length(Sys.glob(paste0(figpath, "*.png"))) > 0L)
  unlink(Sys.glob(paste0(figpath, "*.png")))
  expect_false(daemons(0L, .compute = "ld"))

  options(compute.executor = NULL)
  expect_null(getOption("compute.executor"))
})
