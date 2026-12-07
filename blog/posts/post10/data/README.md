# Data

`diamonds.csv` is a local snapshot of `ggplot2::diamonds` (ggplot2 4.0.3),
documented at <https://ggplot2.tidyverse.org/reference/diamonds.html>. It has
53,940 rows of prices and measurements for round-cut diamonds. Run
`Rscript scripts/export_data.R` from the post folder to regenerate the snapshot
from your installed ggplot2 version.

The outcome is `price`, in US dollars. The predictors are `carat` (weight),
`cut` (cut grade), `color` (D through J), and `clarity` (I1 through IF).
The remaining columns (`depth`, `table`, `x`, `y`, `z`) are retained in
the snapshot for provenance and are excluded from all fits. The analysis
removes identical full rows and keeps equal four-predictor profiles together
when splitting. The output `row_id` refers to the one-based row position
in this CSV before deduplication.
