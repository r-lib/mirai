test_that("mirai_map collects results and propagates errors", {
  skip_unless_connection()
  local_rng_state()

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
  expect_length(m, 3L)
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
  expect_equal(collect_mirai(mp, list(.flat = TRUE))[["x"]], "ab")
  expect_equal(call_mirai(mp)[["x"]][["data"]], "ab")
  mres <- mirai_map(data.frame(1:3, 3:1), sum, .args = list(3L))[.flat]
  expect_identical(mres, rep(7L, 3L))
  expect_null(names(mres))
  named_df <- data.frame(x = 1:2, y = 3:4, row.names = c("a", "b"))
  expect_identical(mirai_map(named_df, sum)[.flat], c(a = 4L, b = 6L))

  add <- function(x = 10L, y = 0L) x + y
  named_col <- matrix(1:2, ncol = 1L, dimnames = list(c("a", "b"), "y"))
  unnamed_col <- matrix(1:2, ncol = 1L, dimnames = list(c("a", "b"), NULL))
  expect_identical(mirai_map(named_col, add)[.flat], c(a = 11L, b = 12L))
  expect_identical(mirai_map(named_col[1L, , drop = FALSE], add)[.flat], c(a = 11L))
  expect_identical(mirai_map(unnamed_col, add)[.flat], c(a = 1L, b = 2L))
  expect_identical(mirai_map(unnamed_col[1L, , drop = FALSE], add)[.flat], c(a = 1L))

  expect_identical(mirai_map(list(c(a = 1, b = 1, c = 1), 3), sum)[.flat], c(3, 3))
  expect_snapshot(mirai_map(list("a"), function(x) x + 1L)[.flat], error = TRUE)
  err <- tryCatch(mirai_map(list(named = "a"), function(x) x + 1L)[.stop], error = identity)
  expect_identical(err$location, 1L)
  expect_identical(err$name, "named")
  expect_type(mirai_map(list(quote(1 + 2)), identity)[][[1]], "language")
  expect_s3_class(mirai_map(data.frame(x = as.Date("2020-01-01")), identity)[][[1]], "Date")
  expect_true(is_mirai_error(mirai_map(1:2, function(x) daemons(1))[][[1]]))
  expect_snapshot(mirai_map(1:2, identity, 1), error = TRUE)
  expect_identical(mirai_map(list(1, NULL), is.null)[], list(FALSE, TRUE))
  expect_equal(mirai_map(1:2, function(x) x + y, as.environment(list(y = 10)))[.flat], 11:12)
  expect_snapshot(everywhere(), error = TRUE)
  expect_snapshot(everywhere({}, 1), error = TRUE)
  expect_false(daemons(0L))
})
