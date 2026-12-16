#########################################################
## MIT-BIH - Build the retained historical V2 channel dataset
## - Input: split MIT-BIH RData files in ETL/mit-bih/source/
##          (MIT-BIH-<name>.RData). Falls back to full bundle if present.
## - Output: harbinger/mit_bih_V2.RData
## - Notes: retained for compatibility with the original example
## - Dataset origin: https://canopus.eic.cefet-rj.br/data/MIT-BIH/MIT-BIH-Dataset.RData
#########################################################

source_dir <- file.path("ETL", "mit-bih", "source")
dir.create(source_dir, recursive = TRUE, showWarnings = FALSE)

split_files <- list.files(
  path = source_dir,
  pattern = "^MIT-BIH-.*\\.RData$",
  full.names = TRUE
)

load_dataset <- function() {
  if (length(split_files) > 0) {
    dataset <- list()
    for (f in split_files) {
      env <- new.env(parent = emptyenv())
      load(f, envir = env)
      obj_names <- ls(env)
      if (length(obj_names) != 1) {
        stop("Expected one object in split file: ", f)
      }
      nm <- obj_names[[1]]
      dataset[[nm]] <- get(nm, envir = env)
    }
    names(dataset) <- names(dataset)
    return(dataset)
  }

  local_file <- Sys.getenv(
    "MIT_BIH_DATA_FILE",
    file.path(source_dir, "MIT-BIH-Dataset.RData")
  )
  if (!file.exists(local_file)) {
    stop(
      "Missing MIT-BIH files. Provide split files in:\n  ",
      source_dir,
      "\nOr place bundle at:\n  ",
      local_file,
      "\nOrigin: https://canopus.eic.cefet-rj.br/data/MIT-BIH/MIT-BIH-Dataset.RData"
    )
  }

  load(local_file)
  if (!exists("dataset")) {
    stop("MIT-BIH bundle did not define `dataset` object.")
  }
  dataset
}

dataset <- load_dataset()

# Build the retained V2 channel-specific dataset.
levels <- c('\'', '!', '"', '(', ')', '*', '/', '?', '@', '[', ']', '^', '`',
            '|', '~', '+', '=', 'A', 'a', 'B', 'D', 'e', 'E', 'F', 'f', 'J',
            'j', 'L', 'N', 'n', 'p', 'Q', 'R', 'r', 'S', 's', 't', 'T', 'u',
            'V', 'x')

# V2
j <- 1
mit_bih_V2 <- list()
for (i in 1:length(dataset)) {
  if (!is.null(dataset[[i]]$V2)) {
    data <- dataset[[i]]$V2$signal
    data <- data[, 1:4]
    colnames(data) <- c("idx", "value", "event", "seq")
    data$seqlen <- 50
    data$seq <- factor(data$seq, levels = levels)
    data$event <- FALSE
    data$event[!is.na(data$seq)] <- TRUE
    mit_bih_V2[[j]] <- data
    names(mit_bih_V2)[j] <- sprintf("%s_V2", names(dataset[i]))
    j <- j + 1
  }
  if (j > 5) break
}
save(mit_bih_V2, file = "harbinger/mit_bih_V2.RData", compress = "xz")

