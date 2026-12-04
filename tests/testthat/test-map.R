test_that("mirai_map collects results and propagates errors", {
  skip_unless_connection()
  rng_kind <- RNGkind()
  had_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  seed <- if (had_seed) get(".Random.seed", envir = globalenv(), inherits = FALSE)
  on.exit({
    RNGkind(rng_kind[[1L]], rng_kind[[2L]], rng_kind[[3L]])
    if (had_seed) {
      assign(".Random.seed", seed, envir = globalenv())
    } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
      rm(".Random.seed", envir = globalenv())
    }
  }, add = TRUE)

  m <- with(daemons(1, dispatcher = FALSE, .compute = "ml"), {
    if (
      tryCatch(mirai_map(list(1, "a", 2), sum)[.stop], error = function(e) TRUE) &&
        tryCatch(mirai_map(list(1, "a", 2), sum)[.flat], error = function(e) TRUE)
    ) {
      mirai_map(1:3, rnorm, .args = list(mean = 20, 2))[]
    }
  })
  expect_false(is_mirai_map(m))
  expect_type(m, "list")
  expect_true(length(m) == 3L)
  expect_true(all(as.logical(lapply(m, is.numeric))))

  d <- daemons(1, dispatcher = FALSE)
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)
  expect_setup_true(d)
  mp <- mirai_map(
    list(x = "a"),
    function(...) do(...),
    do = function(x, y) sprintf("%s%s", x, y),
    .args = list("b")
  )
  expect_printable(mp)
  expect_identical(collect_mirai(mp, list(.flat = TRUE))[["x"]], "ab")
  expect_identical(call_mirai(mp)[["x"]][["data"]], "ab")
  mres <- mirai_map(data.frame(1:3, 3:1), sum, .args = list(3L))[.flat]
  expect_true(all(mres == 7L))
  expect_null(names(mres))
  expect_true(all(mirai_map(list(c(a = 1, b = 1, c = 1), 3), sum)[.flat] == 3))
  expect_error(mirai_map(list("a"), function(x) x + 1L)[.flat])
  expect_type(mirai_map(list(quote(1 + 2)), identity)[][[1]], "language")
  expect_s3_class(
    mirai_map(data.frame(x = as.Date("2020-01-01")), identity)[][[1]],
    "Date"
  )
  expect_true(is_mirai_error(mirai_map(1:2, function(x) daemons(1))[][[1]]))
  expect_error(
    mirai_map(1:2, identity, 1),
    "all `...` arguments must be named",
    fixed = TRUE
  )
  expect_identical(mirai_map(list(1, NULL), is.null)[], list(FALSE, TRUE))
  expect_true(all(
    mirai_map(1:2, function(x) x + y, as.environment(list(y = 10)))[.flat] == 11:12
  ))
  expect_error(everywhere(), "missing expression, perhaps wrap in {}?", fixed = TRUE)
  expect_error(everywhere({}, 1), "all `...` arguments must be named", fixed = TRUE)
  expect_false(daemons(0L))
})
