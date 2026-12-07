predictors <- c("carat", "cut", "color", "clarity")
model_names <- c("Log-linear benchmark", "Regression tree", "Gradient boosting")

rmse <- function(actual, predicted) sqrt(mean((actual - predicted)^2))
mae <- function(actual, predicted) mean(abs(actual - predicted))

load_diamonds <- function() {
  raw <- read.csv("data/diamonds.csv", stringsAsFactors = FALSE)
  stopifnot(nrow(raw) == 53940L, all(complete.cases(raw[c("price", predictors)])),
            all(raw$price > 0), all(raw$carat > 0))
  data <- unique(raw)
  data <- data[c("price", predictors)]
  data$row_id <- which(!duplicated(raw))
  data$group_id <- as.integer(interaction(data[predictors], drop = TRUE))
  for (column in predictors[-1]) data[[column]] <- factor(data[[column]])
  data
}

# Keep exact matches on the four predictors within a single split and fold.
split_diamonds <- function(data, seed = 6400L) {
  set.seed(seed)
  groups <- sort(unique(data$group_id))
  test_groups <- sample(groups, round(0.20 * length(groups)))
  is_test <- data$group_id %in% test_groups
  train <- data[!is_test, ]
  train_groups <- sort(unique(train$group_id))
  fold_by_group <- sample(rep(1:3, length.out = length(train_groups)))
  list(train = train, test = data[is_test, ],
       fold = fold_by_group[match(train$group_id, train_groups)])
}

fit_benchmark <- function(train) {
  model <- lm(log(price) ~ log(carat) + cut + color + clarity, data = train)
  # Duan smearing uses training residuals to estimate prices in dollars.
  list(model = model, smear = mean(exp(residuals(model))))
}

fit_tree <- function(formula, data, depth) {
  rpart::rpart(formula, data = data, method = "anova",
               control = rpart::rpart.control(
                 maxdepth = depth, minbucket = 20L, cp = 0, xval = 0,
                 maxsurrogate = 0, usesurrogate = 0
               ))
}

fit_boosting <- function(train, depth, rounds, rate = 0.12) {
  response <- log(train$price)
  initial <- mean(response)
  fitted <- rep(initial, nrow(train))
  trees <- vector("list", rounds)
  for (i in seq_len(rounds)) {
    train$error <- response - fitted
    trees[[i]] <- fit_tree(error ~ carat + cut + color + clarity, train, depth)
    fitted <- fitted + rate * trees[[i]]$frame$yval[trees[[i]]$where]
  }
  list(initial = initial, trees = trees, rate = rate,
       smear = mean(exp(response - fitted)))
}

predict_dollars <- function(model, new_data, method) {
  switch(method,
    "Log-linear benchmark" = exp(predict(model$model, new_data)) * model$smear,
    "Regression tree" = predict(model, new_data),
    "Gradient boosting" = {
      fitted <- rep(model$initial, nrow(new_data))
      for (tree in model$trees) fitted <- fitted + model$rate * predict(tree, new_data)
      exp(fitted) * model$smear
    }
  )
}

tune_models <- function(train, fold) {
  # The two depths define separate boosting paths. Use the prefixes to
  # evaluate round counts, so each path is fitted only once per fold.
  tree_depths <- c(4L, 7L, 10L)
  boost_depths <- c(2L, 3L)
  boost_rounds <- c(40L, 80L, 120L)
  grid <- rbind(
    data.frame(model = model_names[1], depth = NA_integer_, rounds = NA_integer_),
    data.frame(model = model_names[2], depth = tree_depths, rounds = NA_integer_),
    transform(expand.grid(depth = boost_depths, rounds = boost_rounds),
              model = model_names[3])[c("model", "depth", "rounds")]
  )
  cv_predictions <- matrix(NA_real_, nrow(train), nrow(grid))
  for (k in sort(unique(fold))) {
    training <- train[fold != k, ]
    validation <- train[fold == k, ]
    cv_predictions[fold == k, 1] <- predict_dollars(
      fit_benchmark(training), validation, model_names[1]
    )
    for (i in which(grid$model == model_names[2])) {
      tree <- fit_tree(price ~ carat + cut + color + clarity, training, grid$depth[i])
      cv_predictions[fold == k, i] <- predict_dollars(tree, validation, model_names[2])
    }
    for (depth in boost_depths) {
      model <- fit_boosting(training, depth, max(boost_rounds))
      fitted_train <- rep(model$initial, nrow(training))
      fitted_validation <- rep(model$initial, nrow(validation))
      log_price <- log(training$price)
      for (i in seq_along(model$trees)) {
        tree <- model$trees[[i]]
        fitted_train <- fitted_train + model$rate * tree$frame$yval[tree$where]
        fitted_validation <- fitted_validation + model$rate * predict(tree, validation)
        if (i %in% boost_rounds) {
          column <- which(grid$model == model_names[3] & grid$depth == depth & grid$rounds == i)
          smear <- mean(exp(log_price - fitted_train))
          cv_predictions[fold == k, column] <- exp(fitted_validation) * smear
        }
      }
    }
  }
  stopifnot(!anyNA(cv_predictions))
  grid$cv_rmse <- apply(cv_predictions, 2, function(predicted) rmse(train$price, predicted))
  grid
}

permutation_importance <- function(model, test, method, baseline_rmse, repetitions = 5L) {
  set.seed(6410L)
  importance <- vapply(predictors, function(column) {
    increases <- replicate(repetitions, {
      shuffled <- test
      shuffled[[column]] <- sample(shuffled[[column]])
      rmse(test$price, predict_dollars(model, shuffled, method)) - baseline_rmse
    })
    mean(increases)
  }, numeric(1))
  result <- data.frame(feature = names(importance), rmse_increase = unname(importance))
  result[order(-result$rmse_increase), ]
}

run_analysis <- function() {
  split <- split_diamonds(load_diamonds())
  train <- split$train
  test <- split$test
  stopifnot(!any(train$group_id %in% test$group_id))
  grid <- tune_models(train, split$fold)
  selected <- do.call(rbind, lapply(model_names, function(method) {
    candidates <- grid[grid$model == method, ]
    candidates[which.min(candidates$cv_rmse), ]
  }))
  chosen <- selected$model[which.min(selected$cv_rmse)]
  models <- list(
    fit_benchmark(train),
    fit_tree(price ~ carat + cut + color + clarity, train, selected$depth[2]),
    fit_boosting(train, selected$depth[3], selected$rounds[3])
  )
  predictions <- vapply(seq_along(models), function(i) {
    predict_dollars(models[[i]], test, model_names[i])
  }, numeric(nrow(test)))
  colnames(predictions) <- c("benchmark", "tree", "boosting")

  metrics <- transform(selected,
    test_rmse = apply(predictions, 2, function(p) rmse(test$price, p)),
    test_mae = apply(predictions, 2, function(p) mae(test$price, p)),
    selected = model == chosen
  )
  chosen_index <- match(chosen, model_names)
  importance <- permutation_importance(
    models[[chosen_index]], test, chosen, metrics$test_rmse[chosen_index]
  )
  split_summary <- data.frame(
    stage = c("Training", "Test"),
    rows = c(nrow(train), nrow(test)),
    groups = c(length(unique(train$group_id)), length(unique(test$group_id)))
  )
  dir.create("results", showWarnings = FALSE)
  write.csv(grid, "results/cv_results.csv", row.names = FALSE)
  write.csv(metrics, "results/test_metrics.csv", row.names = FALSE)
  write.csv(importance, "results/permutation_importance.csv", row.names = FALSE)
  write.csv(split_summary, "results/split_summary.csv", row.names = FALSE)
  write.csv(data.frame(row_id = train$row_id, group_id = train$group_id, fold = split$fold),
            "results/training_folds.csv", row.names = FALSE)
  write.csv(data.frame(test[c("row_id", "group_id", "price")], predictions),
            "results/test_predictions.csv", row.names = FALSE)
  list(metrics = metrics, importance = importance, split = split_summary,
       actual = test$price, predicted = predictions[, chosen_index], chosen = chosen)
}
