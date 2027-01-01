test_that("dispatcher daemons accept an explicit RNG state", {
  skip_unless_extended_connection()
  local_rng_state()
  set.seed(1234L)
  rs <- .Random.seed

  url <- local_url()
  setup <- daemons(url = url)
  on.exit(if (daemons_set()) daemons(0L), add = TRUE)
  expect_setup_true(setup)
  m <- mirai(globalenv()[[".Random.seed"]])
  expect_equal(daemon(url = url, autoexit = FALSE, maxtasks = 1L, rs = rs), 3L)
  expect_identical(m[], rs)
  expect_false(daemons(0L))
})

test_that("seeded daemons reproduce RNG results across compute profiles", {
  skip_unless_extended_connection()

  previous_rng_kind <- RNGkind()
  had_random_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  previous_random_seed <- globalenv()[[".Random.seed"]]
  on.exit(
    {
      do.call(RNGkind, as.list(previous_rng_kind))
      if (had_random_seed) {
        assign(".Random.seed", previous_random_seed, envir = globalenv())
      } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
        rm(".Random.seed", envir = globalenv())
      }
    },
    add = TRUE
  )

  setup <- daemons(2, seed = 1234L)
  default_daemons_active <- TRUE
  on.exit(if (default_daemons_active) daemons(0L, .compute = "default"), add = TRUE)
  expect_setup_true(setup)

  expect_equal(launch_local(), 1L)
  expect_type(launch_remote(), "character")
  expect_s3_class(everywhere(TRUE, .min = 3L), "mirai_map")
  m <- mirai_map(1:12, rnorm)[]
  m2 <- mirai_map(1:3, function(x) rnorm(1L) * y, y = 10)[]
  expect_false(reset <- daemons(0))
  default_daemons_active <- !isFALSE(reset)

  setup <- daemons(4, dispatcher = FALSE, seed = 1234L, .compute = "gpu")
  gpu_daemons_active <- TRUE
  on.exit(if (gpu_daemons_active) daemons(0L, .compute = "gpu"), add = TRUE)
  expect_setup_true(setup)

  with_daemons("gpu", {
    expect_s3_class(everywhere(TRUE), "mirai_map")
    n <- mirai_map(1:12, rnorm)[]
    n2 <- mirai_map(1:3, function(x) rnorm(1L) * y, y = 10)[]
    expect_false(reset <- daemons(NULL))
    gpu_daemons_active <- !isFALSE(reset)
  })
  expect_false(daemons_set("gpu"))
  expect_identical(m, n)
  expect_identical(m2, n2)
})

test_that("dispatcher uses independent L'Ecuyer-CMRG streams", {
  skip_unless_extended_connection()

  previous_rng_kind <- RNGkind()
  had_random_seed <- exists(".Random.seed", envir = globalenv(), inherits = FALSE)
  previous_random_seed <- globalenv()[[".Random.seed"]]
  on.exit(
    {
      do.call(RNGkind, as.list(previous_rng_kind))
      if (had_random_seed) {
        assign(".Random.seed", previous_random_seed, envir = globalenv())
      } else if (exists(".Random.seed", envir = globalenv(), inherits = FALSE)) {
        rm(".Random.seed", envir = globalenv())
      }
    },
    add = TRUE
  )

  RNGkind("L'Ecuyer-CMRG")
  set.seed(1546L)
  ref <- vector("list", 5L)
  ref[[1L]] <- globalenv()[[".Random.seed"]]
  for (i in 2:5) {
    ref[[i]] <- parallel::nextRNGStream(ref[[i - 1L]])
  }
  `[[<-`(globalenv(), ".Random.seed", previous_random_seed)
  if (is.null(previous_random_seed)) {
    rm(".Random.seed", envir = globalenv())
  }

  setup <- daemons(4, seed = 1546L)
  daemons_active <- TRUE
  on.exit(if (daemons_active) daemons(0L), add = TRUE)
  expect_setup_true(setup)

  ds <- everywhere(globalenv()[[".Random.seed"]])[]
  for (i in seq_len(4L)) {
    expect_identical(ds[[i]][2:7], ref[[i + 1L]][2:7])
  }
  expect_false(reset <- daemons(0))
  daemons_active <- !isFALSE(reset)
})
