#!/usr/bin/env Rscript

find_repo_root <- function(start = getwd()) {
  current <- normalizePath(start, winslash = "/", mustWork = TRUE)
  repeat {
    if (file.exists(file.path(current, "harbinger", "mit_bih_50k.RData")) &&
        file.exists(file.path(current, "python", "mit_bih_50k.csv.gz"))) {
      return(current)
    }
    parent <- dirname(current)
    if (identical(parent, current)) break
    current <- parent
  }
  stop("Could not locate the generated united artifacts.", call. = FALSE)
}

repo_dir <- find_repo_root()
r_file <- file.path(repo_dir, "harbinger", "mit_bih_50k.RData")
python_file <- file.path(repo_dir, "python", "mit_bih_50k.csv.gz")
r_env <- new.env(parent = emptyenv())
load(r_file, envir = r_env)
r_list <- r_env$mit_bih_50k
r_frame <- do.call(rbind, lapply(names(r_list), function(name) {
  frame <- as.data.frame(r_list[[name]], stringsAsFactors = FALSE)
  frame[] <- lapply(frame, function(column) {
    if (is.factor(column)) as.character(column) else column
  })
  cbind(series = name, frame, stringsAsFactors = FALSE)
}))
row.names(r_frame) <- NULL
python_frame <- utils::read.csv(
  gzfile(python_file),
  stringsAsFactors = FALSE,
  na.strings = ""
)

compare_column <- function(left, right) {
  if (all(is.na(left)) && all(is.na(right))) return(TRUE)
  isTRUE(all.equal(left, right, tolerance = 0))
}
column_checks <- vapply(names(r_frame), function(column) {
  compare_column(r_frame[[column]], python_frame[[column]])
}, logical(1))
structural_checks <- c(
  columns = identical(names(r_frame), names(python_frame)),
  rows = nrow(r_frame) == 3900000L && nrow(python_frame) == 3900000L,
  series = length(r_list) == 78L && length(unique(python_frame$series)) == 78L,
  subjects = length(unique(python_frame$subject)) == 39L,
  observations = all(vapply(r_list, nrow, integer(1)) == 50000L),
  events = sum(python_frame$event) == 13322L,
  sample_start = min(python_frame$sample) == 50001L,
  sample_end = max(python_frame$sample) == 100000L
)
if (!all(column_checks) || !all(structural_checks)) {
  stop(
    "Validation failed: ",
    paste(
      c(names(column_checks)[!column_checks], names(structural_checks)[!structural_checks]),
      collapse = ", "
    ),
    call. = FALSE
  )
}
cat(
  paste(
    "PASS: united MIT-BIH 50k R/Python artifacts are content-identical with",
    "3,900,000 rows, 78 series, 39 subjects, and 13,322 events.\n"
  )
)
