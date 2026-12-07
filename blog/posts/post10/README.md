# Blog Post 10 · What Predicts the Price of a Diamond?

This Quarto post compares a log-linear pricing benchmark, a regression tree,
and gradient boosting on the same held-out diamond data. The data snapshot
is included, so rendering doesn't need an API key, Python, or a live download.

## Render in RStudio

1. Unzip the archive. Open `post10.Rproj`, then open `blogpost10.qmd`.
2. Install any missing R packages in the RStudio Console.

   ```r
   install.packages(c("knitr", "rmarkdown", "rpart", "ggplot2"))
   ```

3. Click **Render**, or run `quarto render blogpost10.qmd` from the post
   folder. This regenerates the results before writing the HTML. The bundled
   `blogpost10.html` is also a self-contained preview.

## Reproduce the analysis without rendering

From the post folder, run:

```sh
Rscript -e 'source("scripts/analysis.R"); invisible(run_analysis())'
```

The split and permutation steps use fixed seeds. The training partition
includes about 80% of the unique four-predictor profiles. The same three
training folds are used for all candidates. Each algorithm's settings and
the preferred method are selected by pooled validation RMSE before test
scores are computed. The selected settings are refitted on all training rows.

| Path | Contents |
| --- | --- |
| `blogpost10.qmd` | Article, figures, and calls into the analysis script |
| `data/diamonds.csv` | Included ggplot2 data snapshot |
| `data/README.md` | Data provenance and variable definitions |
| `scripts/analysis.R` | Grouped split, cross-validation, model fitting, and interpretation |
| `scripts/export_data.R` | Optional regeneration of the data snapshot |
| `results/cv_results.csv` | Pooled validation RMSE for each candidate |
| `results/test_metrics.csv` | Selected settings, validation and test metrics, and preferred model |
| `results/split_summary.csv` and `results/training_folds.csv` | Split counts and training fold membership |
| `results/test_predictions.csv` | Observed prices and all three held-out predictions |
| `results/permutation_importance.csv` | Mean increases in test RMSE from shuffling individual predictors |

## Add to the existing Quarto website

Copy the complete `post10/` folder into the website's `posts/` directory,
alongside the previous posts. If your site lists posts from that directory,
rendering the whole website will add the new post to the listing. Publish
through the site's usual GitHub Pages workflow. The two links for submission
are the published article URL and the GitHub repository containing its source
and replication files.
