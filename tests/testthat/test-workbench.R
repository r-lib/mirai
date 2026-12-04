test_that("Posit Workbench fetch requires a server address off Workbench", {
  if (nzchar(Sys.getenv("RS_SERVER_ADDRESS"))) skip("Running in Posit Workbench")
  expect_error(
    mirai:::posit_workbench_fetch("api/test"),
    "Posit Workbench",
    fixed = TRUE
  )
})

test_that("Posit Workbench launch data and browser cookie fallback work", {
  skip_if_not_installed("secretbase")
  skip_if_not_installed("promises")

  old_server <- Sys.getenv("RS_SERVER_ADDRESS", unset = NA_character_)
  old_cookie <- Sys.getenv("RS_SESSION_RPC_COOKIE", unset = NA_character_)
  ns <- parent.env(getNamespace("mirai"))
  dot <- mirai:::.
  old_pwb <- dot[["pwb_cookie"]]
  original_ncurl <- NULL
  binding_mocked <- FALSE
  binding_restored <- FALSE
  attached_rs <- NULL
  cleanup_complete <- FALSE
  cleanup <- function() {
    if (cleanup_complete) {
      return(invisible())
    }
    dot[["pwb_cookie"]] <- old_pwb
    if (binding_mocked && !binding_restored) {
      restore_binding(ns, "ncurl", original_ncurl)
      binding_restored <<- TRUE
    }
    if (!is.null(attached_rs)) {
      positions <- which(search() == "tools:rstudio")
      positions <- positions[vapply(
        positions,
        function(pos) identical(as.environment(pos), attached_rs),
        logical(1L)
      )]
      if (length(positions)) {
        detach(pos = positions[[1L]])
      }
      attached_rs <<- NULL
    }
    restore_env_var("RS_SERVER_ADDRESS", old_server)
    restore_env_var("RS_SESSION_RPC_COOKIE", old_cookie)
    cleanup_complete <<- TRUE
    invisible()
  }
  on.exit(cleanup(), add = TRUE)

  Sys.setenv(RS_SERVER_ADDRESS = "http://127.0.0.1", RS_SESSION_RPC_COOKIE = "test_cookie")
  expect_true(mirai:::posit_workbench_url() == "http://127.0.0.1/api/launch_job")
  expect_true(mirai:::posit_workbench_headers()[["Cookie"]] == "test_cookie")
  mock_cluster_json <- function(
    name = "k8s-cluster",
    image = "rstudio/r-base:latest",
    profile = "small"
  ) {
    secretbase::jsonenc(list(
      result = list(clusters = list(list(
        name = name,
        type = "Kubernetes",
        defaultImage = image,
        resourceProfiles = list(list(name = profile))
      )))
    ))
  }
  original_ncurl <- mock_binding(ns, "ncurl", function(url, ...) {
    list(status = 200L, data = mock_cluster_json())
  })
  binding_mocked <- TRUE

  result <- mirai:::posit_workbench_data()
  expect_type(result, "character")
  decoded <- secretbase::jsondec(result)
  expect_true(decoded[["method"]] == "launch_job")
  expect_true(decoded[["kwparams"]][["job"]][["cluster"]] == "k8s-cluster")
  expect_true(decoded[["kwparams"]][["job"]][["resourceProfile"]] == "small")
  expect_true(decoded[["kwparams"]][["job"]][["name"]] == "mirai_daemon")
  expect_true(decoded[["kwparams"]][["job"]][["exe"]] == "Rscript")
  expect_true(
    decoded[["kwparams"]][["job"]][["container"]][["image"]] == "rstudio/r-base:latest"
  )
  result2 <- mirai:::posit_workbench_data(rscript = "/usr/bin/Rscript")
  expect_true(
    secretbase::jsondec(result2)[["kwparams"]][["job"]][["exe"]] == "/usr/bin/Rscript"
  )
  decoded <- secretbase::jsondec(mirai:::posit_workbench_data(
    job_name = "analysis_42",
    cluster = "k8s-cluster",
    resource_profile = "small"
  ))
  expect_true(decoded[["kwparams"]][["job"]][["name"]] == "analysis_42")
  expect_true(decoded[["kwparams"]][["job"]][["cluster"]] == "k8s-cluster")
  expect_true(decoded[["kwparams"]][["job"]][["resourceProfile"]] == "small")
  expect_error(
    mirai:::posit_workbench_data(cluster = "no-such"),
    "cluster 'no-such' not found",
    fixed = TRUE
  )
  expect_error(
    mirai:::posit_workbench_data(resource_profile = "no-such"),
    "resource profile 'no-such' not found",
    fixed = TRUE
  )
  decoded <- secretbase::jsondec(mirai:::posit_workbench_data(cpus = 4, memory = 8192))
  expect_null(decoded[["kwparams"]][["job"]][["resourceProfile"]])
  expect_true(decoded[["kwparams"]][["job"]][["resources"]][["cpus"]] == 4)
  expect_true(decoded[["kwparams"]][["job"]][["resources"]][["memory"]] == 8192)
  expect_true(
    secretbase::jsondec(
      mirai:::posit_workbench_data(cpus = 2)
    )[["kwparams"]][["job"]][["resources"]][["memory"]] == 512
  )
  expect_true(
    secretbase::jsondec(
      mirai:::posit_workbench_data(memory = 2048)
    )[["kwparams"]][["job"]][["resources"]][["cpus"]] == 1
  )

  mock_rs <- new.env(parent = emptyenv())
  mock_rs[[".rs.api.viewer"]] <- function(url) {
    nanonext::ncurl_aio(url, headers = c(cookie = "mock_browser_cookie"), timeout = 5000L)
  }
  mock_rs[[".rs.api.executeCommand"]] <- function(...) invisible()
  attach(mock_rs, name = "tools:rstudio")
  attached_rs <- as.environment("tools:rstudio")
  ns[["ncurl"]] <- function(url, ...) list(status = 200L, data = "mock_api_response")
  result <- mirai:::posit_workbench_fetch("api/get_compute_envs")
  expect_true(result[["status"]] == 200L)
  expect_true(result[["cookie"]] == "mock_browser_cookie")
  expect_true(result[["data"]] == "mock_api_response")

  dot[["pwb_cookie"]] <- NULL
  Sys.setenv(RS_SESSION_RPC_COOKIE = "env_cookie")
  expect_true(
    mirai:::posit_workbench_headers()[["X-RS-Session-Server-RPC-Cookie"]] == "env_cookie"
  )
  call_count <- 0L
  ns[["ncurl"]] <- function(url, ...) {
    call_count <<- call_count + 1L
    if (call_count == 1L) {
      list(status = 503L, data = NULL)
    } else {
      list(status = 200L, data = mock_cluster_json("cluster1", "image:latest", "default"))
    }
  }
  result <- mirai:::posit_workbench_data()
  expect_type(result, "character")
  expect_true(dot[["pwb_cookie"]] == "mock_browser_cookie")
  expect_true(mirai:::posit_workbench_headers()[["Cookie"]] == "mock_browser_cookie")

  dot[["pwb_cookie"]] <- NULL
  ns[["ncurl"]] <- function(url, ...) {
    list(status = 200L, data = mock_cluster_json("cluster2", "image:v2", "large"))
  }
  result <- mirai:::posit_workbench_data()
  expect_type(result, "character")
  expect_null(dot[["pwb_cookie"]])
  expect_true(mirai:::posit_workbench_headers()[["Cookie"]] == "env_cookie")

  cleanup()
  expect_type(mirai:::posit_workbench_url(), "character")
  expect_type(mirai:::posit_workbench_headers(), "character")
  if (!nzchar(mirai:::posit_workbench_headers()[["Cookie"]])) {
    expect_error(mirai:::posit_workbench_data(), "Posit Workbench", fixed = TRUE)
  }
})
