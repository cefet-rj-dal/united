#########################################################
## MIT-BIH - Build the frozen 50,000-observation benchmark
## - Input: split MIT-BIH record files under etl/mit-bih/source/
## - Output: harbinger/mit_bih_50k.RData
## - Cohort: 78 leads from 39 independent subjects
## - Block: inclusive source samples 50,001--100,000
#########################################################

find_repo_root <- function(start = getwd()) {
  current <- normalizePath(start, winslash = "/", mustWork = TRUE)
  repeat {
    if (dir.exists(file.path(current, "etl", "mit-bih")) &&
        dir.exists(file.path(current, "harbinger"))) {
      return(current)
    }
    parent <- dirname(current)
    if (identical(parent, current)) break
    current <- parent
  }
  stop("Could not locate the united repository root.", call. = FALSE)
}

repo_dir <- find_repo_root()
source_dir <- file.path(repo_dir, "etl", "mit-bih", "source")
partition_file <- file.path(source_dir, "experimental_partitions.csv")
output_file <- file.path(repo_dir, "harbinger", "mit_bih_50k.RData")
block_start <- 50001L
block_end <- 100000L
block_size <- block_end - block_start + 1L
source_url <- paste0(
  "https://canopus.eic.cefet-rj.br/data/MIT-BIH/",
  "MIT-BIH-Dataset.RData"
)
source_md5 <- "60bce9014ae279d064e1e376157ef9a3"
source_sha256 <- "c703569fdb1a9edc81f334820a67778e82ea4e6a65ec6d976ad1872ab0758a04"

partition <- utils::read.csv(partition_file, stringsAsFactors = FALSE)
if (!all(c("record", "subject", "include") %in% names(partition)) ||
    nrow(partition) != 48L) {
  stop("The partition must describe all 48 MIT-BIH records.", call. = FALSE)
}
selected <- partition[partition$include, , drop = FALSE]
if (nrow(selected) != 39L || anyDuplicated(selected$subject)) {
  stop("The benchmark must contain 39 independent subjects.", call. = FALSE)
}

symbol_levels <- c(
  "'", "!", "\"", "(", ")", "*", "/", "?", "@", "[", "]", "^", "`",
  "|", "~", "+", "=", "A", "a", "B", "D", "e", "E", "F", "f", "J",
  "j", "L", "N", "n", "p", "Q", "R", "r", "S", "s", "t", "T", "u",
  "V", "x"
)
series <- list()
for (record_index in seq_len(nrow(selected))) {
  record_name <- selected$record[[record_index]]
  subject_name <- selected$subject[[record_index]]
  record_file <- file.path(source_dir, paste0("MIT-BIH-", record_name, ".RData"))
  if (!file.exists(record_file)) {
    stop("Missing split MIT-BIH record: ", record_file, call. = FALSE)
  }
  record_env <- new.env(parent = emptyenv())
  loaded <- load(record_file, envir = record_env)
  if (length(loaded) != 1L) {
    stop("Expected one record object in: ", record_file, call. = FALSE)
  }
  record <- record_env[[loaded[[1L]]]]
  lead_names <- names(Filter(
    function(item) is.list(item) && is.data.frame(item$signal),
    record
  ))
  if (length(lead_names) != 2L) {
    stop(record_name, " must contain exactly two signal leads.", call. = FALSE)
  }

  for (lead_name in lead_names) {
    signal <- record[[lead_name]]$signal
    required <- c("sample", "serie", "event", "symbol", "annotation_type")
    if (!all(required %in% names(signal)) || nrow(signal) < block_end) {
      stop(record_name, "_", lead_name, " has an incompatible signal.",
           call. = FALSE)
    }
    raw_event <- !is.na(signal$event) & as.logical(signal$event)
    raw_beat <- raw_event & as.character(signal$annotation_type) == "beat"
    corrected_event <- c(FALSE, raw_beat[-length(raw_beat)])
    corrected_seq <- c(
      NA_character_,
      ifelse(raw_beat[-length(raw_beat)], as.character(signal$symbol[-nrow(signal)]), NA_character_)
    )
    block <- seq.int(block_start, block_end)
    key <- paste(record_name, lead_name, sep = "_")
    series[[key]] <- data.frame(
      idx = seq_len(block_size),
      value = as.numeric(signal$serie[block]),
      event = as.logical(corrected_event[block]),
      seq = factor(corrected_seq[block], levels = symbol_levels),
      seqlen = rep.int(50L, block_size),
      sample = as.integer(signal$sample[block]),
      raw_event = as.logical(raw_event[block]),
      raw_seq = as.character(signal$symbol[block]),
      annotation_type = as.character(signal$annotation_type[block]),
      subject = subject_name,
      stringsAsFactors = FALSE
    )
  }
}

mit_bih_50k <- series[sort(names(series))]
if (length(mit_bih_50k) != 78L ||
    length(unique(vapply(mit_bih_50k, function(x) x$subject[[1L]], character(1)))) != 39L ||
    any(vapply(mit_bih_50k, nrow, integer(1)) != block_size) ||
    sum(vapply(mit_bih_50k, function(x) sum(x$event), integer(1))) != 13322L ||
    any(vapply(mit_bih_50k, function(x) any(!is.finite(x$value)), logical(1)))) {
  stop("The generated MIT-BIH 50k benchmark failed validation.", call. = FALSE)
}

attr(mit_bih_50k, "dataset_version") <- "1.0.0"
attr(mit_bih_50k, "source_url") <- source_url
attr(mit_bih_50k, "source_md5") <- source_md5
attr(mit_bih_50k, "source_sha256") <- source_sha256
attr(mit_bih_50k, "sampling_frequency_hz") <- 360L
attr(mit_bih_50k, "block_start") <- block_start
attr(mit_bih_50k, "block_end") <- block_end
attr(mit_bih_50k, "n_subjects") <- 39L
attr(mit_bih_50k, "reference") <- "one-sample-corrected beat annotations"

dir.create(dirname(output_file), recursive = TRUE, showWarnings = FALSE)
save(mit_bih_50k, file = output_file, compress = "xz")
message(
  "Generated ", normalizePath(output_file, winslash = "/"),
  " with 78 series, 39 subjects, and 3,900,000 observations."
)
