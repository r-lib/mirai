test_that("dispatcher handles two 10,000-task stress loops", {
  skip_unless_extended_connection()
  local_rng_state()

  q <- vector(mode = "list", length = 10000L)
  original_default_packages <- Sys.getenv("R_DEFAULT_PACKAGES", unset = NA_character_)
  on.exit(restore_env_var("R_DEFAULT_PACKAGES", original_default_packages), add = TRUE)
  Sys.setenv(R_DEFAULT_PACKAGES = "stats,utils")

  setup <- daemons(4)
  daemons_active <- TRUE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)
  expect_setup_true(setup)
  Sys.unsetenv("R_DEFAULT_PACKAGES")

  expect_s3_class(everywhere(a <<- FALSE), "mirai_map")
  expect_true(all(everywhere(a <<- TRUE)[.flat]))
  expect_true(all(mirai_map(1:10, function(x) a)[.flat]))

  for (i in seq_len(10000L)) {
    q[[i]] <- mirai(1L)
    attr(q[[i]], "info") <- info()
  }
  expect_true(sum(unlist(collect_mirai(q))) == 10000L)
  expect_true(all(as.logical(lapply(lapply(q, attr, "info"), is.integer))))

  for (i in seq_len(10000L)) {
    q[[i]] <- mirai({
      Sys.sleep(0.001)
      rnorm(1)
    })
    attr(q[[i]], "info") <- info()
  }
  expect_true(length(unique(unlist(collect_mirai(q)))) == 10000L)
  expect_true(all(as.logical(lapply(lapply(q, attr, "info"), is.integer))))
  expect_true(info()[["completed"]] == 20018L)
  expect_false(reset <- daemons(0))
  daemons_active <- !isFALSE(reset)
})
