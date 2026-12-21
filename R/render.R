# mirai ------------------------------------------------------------------------

#' Evaluate Rendered Code Chunks on Daemons
#'
#' Registers mirai as the evaluation executor for chunk routing in \pkg{knitr}
#' and \pkg{litedown} documents (including R Markdown and Quarto). Chunks
#' tagged with a `compute` chunk option then evaluate on a mirai daemon
#' instead of in the host session. Use this to run selected chunks on parallel
#' or remote daemons.
#'
#' Before rendering, set up daemons for each compute profile with [daemons()].
#' Then call `register_render()` once, typically in a setup chunk. For each R
#' code chunk:
#'
#' - `#| compute: gpu` evaluates the chunk on the `"gpu"` compute profile.
#' - `#| compute: true` evaluates the chunk on the `"default"` profile.
#' - An untagged chunk evaluates in the host session, unchanged.
#'
#' Only `TRUE` and non-empty character profile names are valid non-`NULL`
#' `compute` values. Other values, including `FALSE`, error.
#'
#' Registration sets `options(compute.executor = ...)`. The renderers consult
#' this option at each tagged chunk. No renderer package is attached or
#' modified. To unregister, set `options(compute.executor = NULL)`.
#'
#' Use a **single daemon with `cleanup = FALSE`** for each routing profile,
#' for example `daemons(1, .compute = "gpu", cleanup = FALSE)`. This mirrors
#' the usual rendering session: `cleanup = FALSE` preserves the daemon's
#' global environment between chunks, so objects created in one chunk are
#' visible in later chunks on the same profile. A single daemon keeps those
#' chunks in the same process. Chunks on different profiles, and the host
#' session, remain isolated from one another. Inline R code always evaluates
#' in the host session.
#'
#' Each daemon of a routed profile needs the renderer package installed:
#' \pkg{knitr} for \pkg{knitr} documents, or \pkg{litedown} for \pkg{litedown}
#' documents. Use the same version as on the host. The executor checks the
#' daemon for the renderer package before evaluating each routed chunk, and
#' fails with an informative error if it is missing. For \pkg{knitr} chunks
#' that plot, use the same R version on host
#' and daemon: recorded plots are not portable across R or graphics engine
#' versions.
#'
#' You can call `register_render()` more than once. It warns if a different
#' executor is already registered. Each call resets the per-profile
#' single-daemon check, so it runs again on the next routed chunk (for example
#' after a mid-session `daemons(0)`).
#'
#' @return Invisible NULL. Called for the side effect of registering the
#'   executor.
#'
#' @examplesIf interactive()
#' # in a setup chunk of a knitr / R Markdown / Quarto / litedown document:
#' library(mirai)
#' daemons(1, .compute = "gpu", cleanup = FALSE)
#' register_render()
#'
#' @export
#'
register_render <- function() {
  # Older renderers silently evaluate locally; use feature detection because
  # development installs have no first supporting release version.
  ok_knitr <- renderer_supported("knitr", "eng_r_remote")
  ok_litedown <- renderer_supported("litedown", "record_remote")
  ok_knitr ||
    ok_litedown ||
    stop("requires a knitr or litedown version that supports chunk routing", call. = FALSE)
  ex <- getOption("compute.executor")
  if (!is.null(ex) && !identical(ex, render_executor)) {
    warning("overwriting an existing 'compute.executor' registration", call. = FALSE)
  }
  # Reset in place: package namespace bindings are locked.
  rm(list = names(checked), envir = checked)
  options(compute.executor = render_executor)
  invisible()
}

renderer_supported <- function(package, marker) {
  installed <- requireNamespace(package, quietly = TRUE)
  supported <- installed &&
    is.function(get0(marker, envir = asNamespace(package), inherits = FALSE))
  if (installed && !supported) {
    warning(
      sprintf(
        "the installed %s does not support chunk routing; tagged chunks will evaluate locally",
        package
      ),
      call. = FALSE
    )
  }
  supported
}

render_profile <- function(compute) {
  (is.null(compute) || isTRUE(compute)) && return()
  is.character(compute) &&
    length(compute) == 1L &&
    !is.na(compute) &&
    nzchar(compute) ||
    stop("invalid 'compute' chunk option; expected TRUE or a profile name", call. = FALSE)
  compute
}

render_executor <- function(fun, ..., profile) {
  profile <- render_profile(profile)
  # An ephemeral daemon cannot preserve chunk state.
  require_daemons(.compute = profile)
  check_single_daemon(profile)
  # Missing namespaces unserialize as `.GlobalEnv`; check before calling the worker.
  ns <- environmentName(environment(fun))
  check_ns <- nzchar(ns) && ns != "R_GlobalEnv"
  if (check_ns) {
    profile_name <- if (is.null(profile)) .[["cp"]] else profile
    # Task-local bindings cannot be shadowed by daemon globals, including `::`.
    require_namespace <- base::requireNamespace
    base_stop <- base::stop
    base_sprintf <- base::sprintf
  }
  res <- mirai(
    {
      if (check_ns) {
        require_namespace(ns, quietly = TRUE) ||
          base_stop(
            base_sprintf(
              "compute profile '%s' daemon does not have the '%s' package installed; install it there to evaluate routed chunks",
              profile_name,
              ns
            ),
            call. = FALSE
          )
      }
      fun(...)
    },
    .args = environment(),
    .compute = profile
  )[]
  # Preserve the daemon condition class and call.
  is_mirai_error(res) &&
    stop(errorCondition(
      conditionMessage(res),
      class = setdiff(res$condition.class, c("error", "condition")),
      call = conditionCall(res)
    ))
  is_mirai_interrupt(res) && stop("chunk evaluation was cancelled (stop_mirai)", call. = FALSE)
  is_error_value(res) && stop(nng_error(res), call. = FALSE)
  res
}

# Multiple daemons break cross-chunk state; cleanup = FALSE cannot be inspected.
checked <- new.env()

check_single_daemon <- function(profile) {
  key <- if (is.null(profile)) .[["cp"]] else profile
  is.null(checked[[key]]) || return()
  # Sync evaluation occurs in the host process.
  n <- if (isTRUE(compute_env(profile)[["sync"]])) {
    1L
  } else {
    status(.compute = profile)[["connections"]]
  }
  # Zero connections can mean remote daemons are still connecting.
  n == 0L && return()
  checked[[key]] <- TRUE
  if (!identical(n, 1L)) {
    warning(
      sprintf(
        "compute profile '%s' has %d daemons; chunk routing requires a single daemon with cleanup = FALSE",
        key,
        n
      ),
      call. = FALSE
    )
  }
}
