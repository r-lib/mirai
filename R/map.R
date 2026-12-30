# mirai map functions ----------------------------------------------------------

#' mirai Map
#'
#' Asynchronous parallel map of a function over a list or vector using
#' \pkg{mirai}, with optional \pkg{promises} integration. For matrix or
#' dataframe inputs, maps over rows.
#'
#' Sends each application of function `.f` on an element of `.x` (or row of
#' `.x`) for computation in a separate [mirai()] call. If `.x` is named, names
#' are preserved.
#'
#' Takes advantage of \pkg{mirai} scheduling to minimise overall execution
#' time.
#'
#' Facilitates recovery from partial failure by returning all 'miraiError' /
#' 'errorValue' as the case may be, thus allowing only failures to be re-run.
#'
#' This function requires daemons to have previously been set, and will error
#' otherwise.
#'
#' @param .x (list | vector | matrix | data.frame) input to map over. For matrix
#'   or dataframe, maps over rows (see Multiple Map section).
#' @param .f (function) applied to each element of `.x`, or each row of a
#'   matrix / dataframe.
#' @param ... (named arguments) objects referenced but not defined in `.f`.
#' @param .args (list) constant arguments passed to `.f`.
#' @param .promise (function | list) registers a promise against each mirai.
#'   Either an `onFulfilled` function, or a list of (`onFulfilled`,
#'   `onRejected`) functions for [promises::then()]. Requires the \pkg{promises}
#'   package.
#' @inheritParams mirai
#'
#' @return A 'mirai_map' (list of 'mirai' objects).
#'
#' @section Collection Options:
#'
#' `x[]` collects the results of a 'mirai_map' `x` and returns a list. This will
#' wait for all asynchronous operations to complete if still in progress,
#' blocking but user-interruptible.
#'
#' `x[.flat]` collects and flattens map results to a vector, checking that
#' they are of the same type to avoid coercion. Note: errors if an 'errorValue'
#' has been returned or results are of differing type.
#'
#' `x[.progress]` collects map results whilst showing a progress bar from
#' the \pkg{cli} package, if installed, with completion percentage and ETA, or
#' else a simple text progress indicator. Note: if the map operation completes
#' too quickly then the progress bar may not show at all.
#'
#' To update an existing \pkg{cli} progress bar instead of creating one, e.g.
#' to span a single bar over multiple map operations, supply the bar id via the
#' `options` argument of [collect_mirai()].
#'
#' `x[.stop]` collects map results applying early stopping, which stops at
#' the first failure and cancels remaining operations.
#'
#' The options above may be combined in the manner of: \cr
#' `x[.stop, .progress]` which applies early stopping together with a
#' progress indicator.
#'
#' @section Multiple Map:
#'
#' If `.x` is a matrix or dataframe (or other object with 'dim' attributes),
#' *multiple* map is performed over its **rows**. Character row names are
#' preserved as names of the output.
#'
#' This allows map over 2 or more arguments, and `.f` should accept at least as
#' many arguments as there are columns. If the dataframe has column names, or
#' the matrix has column dimnames, arguments are passed to `.f` by name.
#'
#' To map over **columns** instead, first wrap a dataframe in [as.list()], or
#' transpose a matrix using [t()].
#'
#' @section Nested Maps:
#'
#' To run maps within maps, the function provided to the outer map must include
#' a call to [daemons()] to set daemons for the inner map. To guard against
#' inadvertently spawning an excessive number of daemons on the same machine,
#' attempting to launch local daemons within a map using `daemons(n)` will
#' error.
#'
#' When the outer daemons run on remote machines and you want local daemons on
#' each, use 2 separate calls instead of `daemons(n)`:
#' `daemons(url = local_url()); launch_local(n)`. This is equivalent, and is
#' permitted from within a map.
#'
#' @examplesIf interactive()
#' daemons(4)
#'
#' # perform and collect mirai map
#' mm <- mirai_map(c(a = 1, b = 2, c = 3), rnorm)
#' mm
#' mm[]
#'
#' # map with constant args specified via '.args'
#' mirai_map(1:3, rnorm, .args = list(n = 5, sd = 2))[]
#'
#' # flatmap with helper function passed via '...'
#' mirai_map(
#'   10^(0:9),
#'   function(x) rnorm(1L, valid(x)),
#'   valid = function(x) min(max(x, 0L), 100L)
#' )[.flat]
#'
#' # unnamed matrix multiple map: arguments passed to function by position
#' (mat <- matrix(1:4, nrow = 2L))
#' mirai_map(mat, function(x = 10, y = 0, z = 0) x + y + z)[.flat]
#'
#' # named matrix multiple map: arguments passed to function by name
#' (mat <- matrix(1:4, nrow = 2L, dimnames = list(c("a", "b"), c("y", "z"))))
#' mirai_map(mat, function(x = 10, y = 0, z = 0) x + y + z)[.flat]
#'
#' # dataframe multiple map: using a function taking '...' arguments
#' df <- data.frame(a = c("Aa", "Bb"), b = c(1L, 4L))
#' mirai_map(df, function(...) sprintf("%s: %d", ...))[.flat]
#'
#' # indexed map over a vector (using a dataframe)
#' v <- c("egg", "got", "ten", "nap", "pie")
#' mirai_map(
#'   data.frame(1:length(v), v),
#'   sprintf,
#'   .args = list(fmt = "%d_%s")
#' )[.flat]
#'
#' # return a 'mirai_map' object, check for resolution, collect later
#' mp <- mirai_map(2:4, function(x) runif(1L, x, x + 1))
#' unresolved(mp)
#' mp
#' mp[.flat]
#' unresolved(mp)
#'
#' # progress indicator counts up from 0 to 4 seconds
#' res <- mirai_map(1:4, Sys.sleep)[.progress]
#'
#' # stops early when second element returns an error
#' tryCatch(mirai_map(list(1, "a", 3), sum)[.stop], error = identity)
#'
#' daemons(0)
#'
#' @examplesIf interactive() && requireNamespace("promises", quietly = TRUE)
#' # promises example that outputs the results, including errors, to the console
#' daemons(1, dispatcher = FALSE)
#' ml <- mirai_map(
#'   1:30,
#'   function(i) {Sys.sleep(0.1); if (i == 30) stop(i) else i},
#'   .promise = list(
#'     function(x) cat(paste(x, "")),
#'     function(x) { cat(conditionMessage(x), "\n"); daemons(0) }
#'   )
#' )
#'
#' @export
#'
mirai_map <- function(.x, .f, ..., .args = list(), .promise = NULL, .compute = NULL) {
  envir <- require_env(.compute, environment())
  is.function(.f) || stop(sprintf(._[["function_required"]], typeof(.f)))

  spn <- otel_map_span(envir)

  globals <- validate_globals(list(...))
  disp <- envir[["dispatcher"]]
  gated <- !is.null(disp) && !envir[["unbounded"]]

  dispatch_one <- function(elem, .expr) {
    gated && .dispatcher_gate(disp)
    do_mirai(
      .expr,
      globals,
      list(.f = .f, .x = elem, .args = .args, .mirai_within_map = TRUE),
      NULL,
      envir
    )
  }

  dx <- dim(.x)
  vec <- if (is.null(dx)) {
    expr <- quote(do.call(.f, c(list(.x), .args), quote = TRUE))
    `names<-`(lapply(.x, dispatch_one, expr), names(.x))
  } else if (is.data.frame(.x)) {
    expr <- quote(do.call(.f, c(.x, .args), quote = TRUE))
    rn <- attr(.x, "row.names", exact = TRUE)
    `names<-`(
      lapply(seq_len(dx[1L]), function(i) dispatch_one(lapply(.x, `[[`, i), expr)),
      if (is.character(rn)) rn
    )
  } else {
    expr <- quote(do.call(.f, c(as.list(.x), .args), quote = TRUE))
    dn <- if (is.matrix(.x)) dimnames(.x)
    fix_names <- dx[2L] == 1L && !is.null(dn[[1L]])
    `names<-`(
      lapply(seq_len(dx[1L]), function(i) {
        row <- .x[i, ]
        if (fix_names) {
          names(row) <- dn[[2L]]
        }
        dispatch_one(row, expr)
      }),
      dn[[1L]]
    )
  }

  if (length(.promise)) {
    if (is.list(.promise)) {
      lapply(vec, promises::then, .promise[[1L]], .promise[2L][[1L]])
    } else {
      lapply(vec, promises::then, .promise)
    }
  }

  invisible(`class<-`(vec, "mirai_map"))
}

#' @export
#'
`[.mirai_map` <- function(x, ...) {
  missing(..1) && return(collect_aio_(x))

  dots <- eval(`[[<-`(substitute(alist(...)), 1L, quote(list)), envir = .opts)
  mmap(x, dots, envir = parent.frame())
}

#' @export
#'
print.mirai_map <- function(x, ...) {
  xlen <- length(x)
  cat(sprintf("< mirai map [%d/%d] >\n", xlen - .unresolved(x), xlen), file = stdout())
  invisible(x)
}

#' mirai Map Options
#'
#' Expressions to be provided to the `[]` method for 'mirai_map' objects.
#'
#' @inheritSection mirai_map Collection Options
#'
#' @keywords internal
#' @export
#'
.flat <- compiler::compile(quote(
  if (i == 0L) {
    xi <- TRUE
  } else {
    is_error_value(xi) && stop_m(x, i, xi)
    if (typeof(xi) != typ) {
      i == 1L ||
        {
          stop_mirai(x)
          cli_enabled ||
            stop(
              sprintf("Cannot flatten outputs of differing type: %s / %s", typ, typeof(xi)),
              call. = FALSE
            )
          cli::cli_abort(
            c(`!` = "cannot flatten outputs of differing type: {typ} / {typeof(xi)}"),
            location = i,
            name = names(x)[i],
            call = quote(mirai_map())
          )
        }
      typ <<- typeof(xi)
    }
  }
))

#' @rdname dot-flat
#' @export
#'
.progress <- compiler::compile(quote(
  if (cli_enabled) {
    if (i == 0L) {
      options <- .[["progress"]]
      `[[<-`(., "progress", NULL)
      if (!is.integer(options)) {
        id <- if (is.list(options)) {
          fmls <- setdiff(
            names(formals(cli::cli_progress_bar)),
            c("total", "current", "auto_terminate", ".envir")
          )
          do.call(
            cli::cli_progress_bar,
            c(
              list(total = xlen, current = FALSE, auto_terminate = TRUE, .envir = envir),
              options[names(options) %in% fmls]
            )
          )
        } else {
          cli::cli_progress_bar(
            name = options,
            type = NULL,
            total = xlen,
            current = FALSE,
            auto_terminate = TRUE,
            .envir = envir
          )
        }
        options <- `names<-`(1L, id)
      }
    } else {
      cli::cli_progress_update(inc = options, id = names(options))
    }
  } else {
    cat(sprintf("\r[ %d / %d %s", i, xlen, if (i < xlen) ".... ]" else "done ]\n"), file = stderr())
  }
))

#' @rdname dot-flat
#' @export
#'
.stop <- compiler::compile(quote(is_error_value(xi) && stop_m(x, i, xi)))

# internals --------------------------------------------------------------------

mmap <- function(x, dots, envir = parent.frame()) {
  expr <- if (length(dots) > 1L) do.call(expression, dots) else dots[[1L]]
  xlen <- length(x)
  i <- 0L
  typ <- xi <- FALSE
  collect_map <- function(i) {
    xi <- collect_aio_(x[[i]])
    eval(expr)
    xi
  }
  eval(expr)
  out <- `names<-`(lapply(seq_len(xlen), collect_map), names(x))
  xi && return(unlist(out, recursive = FALSE))
  out
}

stop_m <- function(x, i, xi) {
  stop_mirai(x)
  msg <- if (is_mirai_error(xi)) {
    attr(xi, "message")
  } else if (is_mirai_interrupt(xi)) {
    "Interrupted"
  } else {
    nng_error(xi)
  }
  cli_enabled || stop(sprintf("In index %d:\n%s", i, msg), call. = FALSE)
  name <- names(x)[i]
  cli::cli_abort(
    c(i = "In index: {i}.", i = if (length(name) && nzchar(name)) "With name: {name}."),
    location = i,
    name = name,
    parent = if (is_mirai_error(xi)) {
      `class<-`(attributes(xi), c("error", "condition"))
    } else {
      errorCondition(msg)
    },
    call = quote(mirai_map())
  )
}
