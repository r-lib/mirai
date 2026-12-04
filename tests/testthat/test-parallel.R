library(parallel)

test_that("mirai clusters support parallel operations and RNG streams", {
  skip_unless_connection()
  previous_default <- tryCatch(getDefaultCluster(), error = function(e) NULL)
  on.exit(setDefaultCluster(previous_default), add = TRUE)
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

  cluster <- make_cluster(1)
  on.exit({
    if (daemons_set(attr(cluster, "id"))) stop_cluster(cluster)
  }, add = TRUE)
  expect_s3_class(cluster, "miraiCluster")
  expect_s3_class(cluster, "cluster")
  expect_true(length(cluster) == 1L)
  expect_s3_class(cluster[[1]], "miraiNode")
  expect_printable(cluster[[1]])
  expect_type(cluster[1], "list")
  expect_type(launch_remote(cluster), "character")
  expect_type(launch_remote(cluster[[1L]]), "character")
  expect_type(status(cluster), "list")
  clusterSetRNGStream(cluster, 123)
  j <- clusterEvalQ(cluster, expr = globalenv()[[".Random.seed"]])
  a <- parSapply(cluster, 1:4, runif)
  setDefaultCluster(cluster)
  res <- parLapply(X = 1:10, fun = rnorm)
  expect_type(res, "list")
  expect_true(length(res) == 10L)
  expect_type(res[[1L]], "double")
  expect_true(length(res[[1L]]) == 1L)
  expect_type(res[[10L]], "double")
  expect_true(length(res[[10L]]) == 10L)
  res <- parLapplyLB(X = 1:10, fun = rnorm)
  expect_type(res, "list")
  expect_true(length(res) == 10L)
  expect_type(res[[1L]], "double")
  expect_true(length(res[[1L]]) == 1L)
  expect_type(res[[10L]], "double")
  expect_true(length(res[[10L]]) == 10L)
  expect_identical(parSapply(NULL, 1:4, factorial), c(1, 2, 6, 24))
  expect_identical(
    parSapplyLB(NULL, 1:8, factorial),
    c(1, 2, 6, 24, 120, 720, 5040, 40320)
  )
  df <- data.frame(a = c(1, 2, 3), b = c(6, 7, 8))
  expect_identical(parApply(cluster, df, 2, sum), `names<-`(c(6, 21), c("a", "b")))
  expect_identical(parCapply(cluster, df, sum), `names<-`(c(6, 21), c("a", "b")))
  expect_identical(
    parRapply(cluster, df, sum),
    `names<-`(c(7, 9, 11), c("1", "2", "3"))
  )
  res <- clusterEvalQ(expr = globalenv()[[".Random.seed"]][[1L]])
  expect_type(res[[1L]], "integer")
  expect_error(
    clusterEvalQ(cluster, elephant()),
    "Error in elephant(): could not find function \"elephant\"",
    fixed = TRUE
  )
  expect_null(stop_cluster(cluster))

  cl <- make_cluster(1)
  on.exit(if (daemons_set(attr(cl, "id"))) stopCluster(cl), add = TRUE)
  expect_s3_class(cl, "miraiCluster")
  expect_true(attr(cl, "id") != attr(cluster, "id"))
  clusterSetRNGStream(cl, 123)
  k <- clusterEvalQ(cl, expr = globalenv()[[".Random.seed"]])
  b <- parSapply(cl, 1:4, runif)
  expect_identical(j, k)
  expect_identical(a, b)
  expect_identical(clusterApply(cl, 1:2, get("+"), 3), list(4, 5))
  xx <- 1
  clusterExport(cl, "xx", environment())
  expect_identical(clusterCall(cl, function(y) xx + y, 2), list(3))
  expect_identical(
    clusterMap(
      cl,
      function(x, y) seq_len(x) + y,
      c(a = 1, b = 2, c = 3),
      c(A = 10, B = 0, C = -10)
    ),
    list(a = 11, b = c(1, 2), c = c(-9, -8, -7))
  )
  expect_identical(parSapply(cl, 1:20, get("+"), 3), as.double(4:23))
  expect_null(stopCluster(cl))
  expect_error(
    parLapply(cluster, 1:10, runif),
    "cluster is no longer active",
    fixed = TRUE
  )

  url_cluster <- make_cluster(url = local_url())
  on.exit({
    if (daemons_set(attr(url_cluster, "id"))) stopCluster(url_cluster)
  }, add = TRUE)
  expect_printable(url_cluster)
  expect_null(stopCluster(url_cluster))

  remote_cluster <- make_cluster(n = 1, url = local_url(), remote = remote_config())
  on.exit({
    if (daemons_set(attr(remote_cluster, "id"))) stopCluster(remote_cluster)
  }, add = TRUE)
  expect_printable(remote_cluster)
  expect_null(stopCluster(remote_cluster))
})

test_that("load balancing handles more tasks than nodes", {
  skip_unless_extended_connection()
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

  cl <- make_cluster(2)
  on.exit(if (daemons_set(attr(cl, "id"))) stopCluster(cl), add = TRUE)
  res <- parLapplyLB(cl, 1:6, function(i) i * 2L)
  expect_identical(res, as.list(seq(2L, 12L, by = 2L)))
  expect_identical(parSapplyLB(cl, 1:6, function(i) i + 1L), 2:7)
  expect_null(stopCluster(cl))
})
