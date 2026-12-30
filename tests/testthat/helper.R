connection <- local({
  connected <- !is_error_value(collect_mirai(mirai(TRUE, .timeout = 2000L)))
  function() connected
})

extended_tests <- function() identical(Sys.getenv("NOT_CRAN"), "true")

skip_unless_connection <- function() {
  if (!connection()) skip("Initial mirai connection probe failed")
}

skip_unless_extended <- function() {
  if (!extended_tests()) skip("Extended tests require NOT_CRAN=true")
}

skip_unless_extended_connection <- function() {
  skip_unless_connection()
  skip_unless_extended()
}

expect_setup_true <- function(x) {
  expect_true(x)
  if (!isTRUE(x)) {
    stop("Required test setup failed", call. = FALSE)
  }
  invisible(x)
}

expect_printable <- function(x) {
  output <- capture.output(print(x))
  expect_true(is.character(output))
  invisible(x)
}

normalize_if_error <- function(x) {
  gsub("Error in `if [^`]+`:", "Error:", x)
}

normalize_dial_error <- function(x) {
  gsub("! (3|9) \\| (Invalid argument|Not supported)", "! NNG URL error", x)
}

mock_binding <- function(ns, name, value) {
  original <- ns[[name]]
  unlockBinding(name, ns)
  ns[[name]] <- value
  original
}

restore_binding <- function(ns, name, value) {
  ns[[name]] <- value
  lockBinding(name, ns)
}

restore_env_var <- function(name, value) {
  if (is.na(value)) {
    Sys.unsetenv(name)
  } else {
    do.call(Sys.setenv, setNames(list(value), name))
  }
}

local_rng_state <- function(frame = parent.frame()) {
  kind <- RNGkind()
  had_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  seed <- if (had_seed) get(".Random.seed", envir = globalenv(), inherits = FALSE)
  thunk <- as.call(list(function() {
    do.call(RNGkind, as.list(kind))
    if (had_seed) {
      assign(".Random.seed", seed, envir = globalenv())
    } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
      rm(".Random.seed", envir = globalenv())
    }
  }))
  do.call(on.exit, list(thunk, add = TRUE), envir = frame)
  invisible()
}
