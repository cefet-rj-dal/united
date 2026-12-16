#########################################################
## Build miniature RData files for the R package data/
#########################################################

harbinger_dir <- "harbinger"
output_dir <- "data"

if (!dir.exists(harbinger_dir)) stop("Missing harbinger/ directory.")
dir.create(output_dir, showWarnings = FALSE, recursive = TRUE)

make_mini <- function(obj) {
  custom_attributes <- attributes(obj)[setdiff(
    names(attributes(obj)),
    c("names", "row.names", "class")
  )]
  if (is.data.frame(obj)) {
    out <- utils::head(obj, 30)
    attributes(out)[names(custom_attributes)] <- custom_attributes
    return(out)
  }
  if (is.list(obj)) {
    if (length(obj) == 0) return(obj)
    first <- obj[[1]]
    if (is.data.frame(first)) first <- utils::head(first, 30)
    out <- list(first)
    names(out) <- names(obj)[1]
    attributes(out)[names(custom_attributes)] <- custom_attributes
    return(out)
  }
  obj
}

files <- list.files(harbinger_dir, pattern = "\\.RData$", full.names = TRUE)
if (length(files) == 0) stop("No .RData files found in harbinger/.")

for (file in files) {
  env <- new.env(parent = emptyenv())
  load(file, envir = env)
  object_names <- sort(ls(env))
  if (length(object_names) == 0) next
  name <- object_names[[1L]]
  mini <- make_mini(get(name, envir = env))
  attr(mini, "url") <- sprintf(
    paste0(
      "https://raw.githubusercontent.com/cefet-rj-dal/united/",
      "refs/heads/main/harbinger/%s"
    ),
    basename(file)
  )
  assign(name, mini)
  save(
    list = name,
    file = file.path(output_dir, basename(file)),
    compress = "xz"
  )
  rm(list = name)
}

message("R miniatures generated: ", length(files))
