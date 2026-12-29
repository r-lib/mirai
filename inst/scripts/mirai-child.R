eval(
  local({
    args <- commandArgs(trailingOnly = TRUE)
    if (length(args) != 1L || !grepl("^([0-9a-f][0-9a-f])+$", args)) {
      quit(save = "no", status = 2L)
    }
    unhex <- function(x) {
      n <- nchar(x)
      s <- rawToChar(as.raw(strtoi(substring(x, seq.int(1L, n, 2L), seq.int(2L, n, 2L)), 16L)))
      Encoding(s) <- "UTF-8"
      s
    }
    parse(text = unhex(args[[1L]]))
  }),
  envir = globalenv()
)
