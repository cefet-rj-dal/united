#########################################################
## MIT-BIH - Build the standardized motif benchmarks
## - Input: split MIT-BIH records under etl/mit-bih/source/
## - Outputs: mit_bih_50k, mit_bih_350k, and mit_bih_650k
## - Cohort: 78 leads from 39 independent subjects
#########################################################

find_repo_root <- function(start = getwd()) {
  current <- normalizePath(start, winslash = "/", mustWork = TRUE)
  repeat {
    if (dir.exists(file.path(current, "etl", "mit-bih")) &&
        dir.exists(file.path(current, "harbinger"))) return(current)
    parent <- dirname(current)
    if (identical(parent, current)) break
    current <- parent
  }
  stop("Could not locate the united repository root.", call. = FALSE)
}

repo_dir <- find_repo_root()
source_dir <- file.path(repo_dir, "etl", "mit-bih", "source")
partition_file <- file.path(source_dir, "experimental_partitions.csv")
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

build_benchmark <- function(name, block_start, block_end, scientific_role) {
  block_size <- block_end - block_start + 1L
  series <- list()

  for (record_index in seq_len(nrow(selected))) {
    record_name <- selected$record[[record_index]]
    subject_name <- selected$subject[[record_index]]
    record_file <- file.path(
      source_dir,
      paste0("MIT-BIH-", record_name, ".RData")
    )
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
        ifelse(
          raw_beat[-length(raw_beat)],
          as.character(signal$symbol[-nrow(signal)]),
          NA_character_
        )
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
    rm(record, record_env)
  }

  benchmark <- series[sort(names(series))]
  event_count <- sum(vapply(
    benchmark,
    function(frame) sum(frame$event),
    integer(1)
  ))
  if (length(benchmark) != 78L ||
      length(unique(vapply(
        benchmark,
        function(frame) frame$subject[[1L]],
        character(1)
      ))) != 39L ||
      any(vapply(benchmark, nrow, integer(1)) != block_size) ||
      any(vapply(
        benchmark,
        function(frame) any(!is.finite(frame$value)),
        logical(1)
      ))) {
    stop("The generated ", name, " benchmark failed validation.",
         call. = FALSE)
  }

  attr(benchmark, "dataset_version") <- "1.0.0"
  attr(benchmark, "source_url") <- source_url
  attr(benchmark, "source_md5") <- source_md5
  attr(benchmark, "source_sha256") <- source_sha256
  attr(benchmark, "sampling_frequency_hz") <- 360L
  attr(benchmark, "block_start") <- block_start
  attr(benchmark, "block_end") <- block_end
  attr(benchmark, "n_subjects") <- 39L
  attr(benchmark, "n_events") <- event_count
  attr(benchmark, "reference") <- "one-sample-corrected beat annotations"
  attr(benchmark, "scientific_role") <- scientific_role

  output_file <- file.path(repo_dir, "harbinger", paste0(name, ".RData"))
  assign(name, benchmark)
  save(list = name, file = output_file, compress = "xz")
  rm(list = name)
  rm(benchmark, series)
  invisible(gc())
  message(
    "Generated ", normalizePath(output_file, winslash = "/"),
    " with ", format(78L * block_size, big.mark = ","),
    " rows and ", format(event_count, big.mark = ","), " events."
  )
}

build_benchmark(
  "mit_bih_50k", 50001L, 100000L,
  "frozen scientific comparison and sensitivity benchmark"
)
build_benchmark(
  "mit_bih_350k", 1L, 350000L,
  "medium-scale runtime and scalability benchmark"
)
build_benchmark(
  "mit_bih_650k", 1L, 650000L,
  "large-scale runtime and scalability benchmark"
)
