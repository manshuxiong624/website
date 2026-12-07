# Run from the post10 directory to regenerate the packaged data snapshot.
stopifnot(requireNamespace("ggplot2", quietly = TRUE))
write.csv(ggplot2::diamonds, "data/diamonds.csv", row.names = FALSE)
