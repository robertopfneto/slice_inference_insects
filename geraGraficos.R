library("ggplot2")
library("gridExtra")
library("dplyr")
library("tidyr")
library("Metrics")

options(scipen = 999)

RESULTS_CSV <- "results/results.csv"
COUNTING_CSV <- "results/counting.csv"
PLOTS_DIR <- "results/plots"

dir.create(file.path(PLOTS_DIR, "boxplots"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(PLOTS_DIR, "counting"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(PLOTS_DIR, "tables"), recursive = TRUE, showWarnings = FALSE)

model_levels <- c(
  "ALL_640_YOLOV8N",
  "ALL_640_Faster",
  "SAHI_YOLOV8N",
  "SAHI_Faster",
  "ASAHI_YOLOV8N",
  "ASAHI_Faster",
  "ASAHI_RECT_YOLOV8N",
  "ASAHI_RECT_Faster"
)

model_labels <- c(
  "ALL_640_YOLOV8N" = "Baseline YOLOv8N",
  "ALL_640_Faster" = "Baseline Faster",
  "SAHI_YOLOV8N" = "SAHI YOLOv8N",
  "SAHI_Faster" = "SAHI Faster",
  "ASAHI_YOLOV8N" = "ASAHI YOLOv8N",
  "ASAHI_Faster" = "ASAHI Faster",
  "ASAHI_RECT_YOLOV8N" = "ASAHI-AR YOLOv8N",
  "ASAHI_RECT_Faster" = "ASAHI-AR Faster"
)

model_colors <- c(
  "ALL_640_YOLOV8N" = "#1A1A2E",
  "ALL_640_Faster" = "#7F4F24",
  "SAHI_YOLOV8N" = "#4E79A7",
  "SAHI_Faster" = "#F28E2B",
  "ASAHI_YOLOV8N" = "#76B7B2",
  "ASAHI_Faster" = "#59A14F",
  "ASAHI_RECT_YOLOV8N" = "#B07AA1",
  "ASAHI_RECT_Faster" = "#E15759"
)

wrap_model_labels <- function(labels) {
  labels <- gsub("Baseline ", "Baseline\n", labels, fixed = TRUE)
  labels <- gsub("SAHI ", "SAHI\n", labels, fixed = TRUE)
  labels <- gsub("ASAHI ", "ASAHI\n", labels, fixed = TRUE)
  labels <- gsub("ASAHI-AR ", "ASAHI-AR\n", labels, fixed = TRUE)
  labels
}

metricas_label <- list(
  mAP50 = "mAP@50",
  mAP75 = "mAP@75",
  mAP = "mAP@[.5:.95]",
  precision = "Precision",
  recall = "Recall",
  fscore = "F1-Score",
  MAE = "MAE",
  RMSE = "RMSE",
  r = "Pearson r"
)

read_experiment_csv <- function(path) {
  if (!file.exists(path)) {
    stop("Arquivo nao encontrado: ", path)
  }
  read.csv(path, stringsAsFactors = FALSE)
}

prepare_results <- function(df) {
  required <- c("models", "fold", names(metricas_label))
  missing <- setdiff(required, names(df))
  if (length(missing) > 0) {
    stop("Colunas ausentes em results.csv: ", paste(missing, collapse = ", "))
  }

  df %>%
    filter(!grepl("DETR", models, ignore.case = TRUE)) %>%
    filter(models %in% model_levels) %>%
    mutate(
      fold = as.integer(fold),
      models = factor(models, levels = model_levels),
      model_label = factor(model_labels[as.character(models)],
                           levels = model_labels[model_levels])
    )
}

prepare_counting <- function(df) {
  required <- c("models", "fold", "image_name", "groundtruth", "predicted")
  missing <- setdiff(required, names(df))
  if (length(missing) > 0) {
    stop("Colunas ausentes em counting.csv: ", paste(missing, collapse = ", "))
  }

  df %>%
    filter(!grepl("DETR", models, ignore.case = TRUE)) %>%
    filter(models %in% model_levels) %>%
    mutate(
      fold = as.integer(fold),
      models = factor(models, levels = model_levels),
      model_label = factor(model_labels[as.character(models)],
                           levels = model_labels[model_levels])
    )
}

validate_complete_results <- function(df) {
  expected <- expand.grid(
    models = model_levels,
    fold = 1:5,
    stringsAsFactors = FALSE
  )
  observed <- df %>%
    mutate(models = as.character(models)) %>%
    count(models, fold, name = "n")

  missing <- expected %>%
    anti_join(observed, by = c("models", "fold"))
  duplicates <- observed %>%
    filter(n > 1)

  if (nrow(missing) > 0) {
    warning("Combinacoes ausentes no results.csv apos remover DETR:\n",
            paste(apply(missing, 1, paste, collapse = " fold "), collapse = "\n"))
  }
  if (nrow(duplicates) > 0) {
    warning("Combinacoes duplicadas no results.csv:\n",
            paste(apply(duplicates, 1, paste, collapse = " "), collapse = "\n"))
  }
}

dados <- read_experiment_csv(RESULTS_CSV) %>% prepare_results()
dadosContagem <- read_experiment_csv(COUNTING_CSV) %>% prepare_counting()
validate_complete_results(dados)

cat("Modelos usados na analise:\n")
print(table(dados$models))

# -------------------------------------------------------------------
# Mean +/- standard-deviation table by combination
summary_table <- dados %>%
  group_by(models, model_label) %>%
  summarise(
    folds = n(),
    across(
      all_of(names(metricas_label)),
      list(mean = ~ mean(.x, na.rm = TRUE), sd = ~ sd(.x, na.rm = TRUE)),
      .names = "{.col}_{.fn}"
    ),
    .groups = "drop"
  )

write.csv(
  summary_table,
  file.path(PLOTS_DIR, "tables", "summary_mean_sd_no_detr.csv"),
  row.names = FALSE
)

# -------------------------------------------------------------------
# Statistical groups by detector and strategy
strategy_labels <- c(
  "ALL_640" = "Baseline",
  "SAHI" = "SAHI",
  "ASAHI" = "ASAHI",
  "ASAHI_RECT" = "ASAHI-AR"
)

extract_strategy <- function(model_name) {
  if (grepl("^ALL_640_", model_name)) return("ALL_640")
  if (grepl("^SAHI_", model_name)) return("SAHI")
  if (grepl("^ASAHI_RECT_", model_name)) return("ASAHI_RECT")
  if (grepl("^ASAHI_", model_name)) return("ASAHI")
  return(NA_character_)
}

extract_detector <- function(model_name) {
  if (grepl("YOLOV8N$", model_name)) return("YOLOv8N")
  if (grepl("Faster$", model_name)) return("Faster R-CNN")
  return(NA_character_)
}

metric_direction <- c(
  mAP50 = "max",
  mAP75 = "max",
  mAP = "max",
  precision = "max",
  recall = "max",
  fscore = "max",
  MAE = "min",
  RMSE = "min",
  r = "max"
)

selected_group_metrics <- c("mAP50", "mAP", "precision", "recall", "fscore", "MAE", "RMSE", "r")

scott_knott_groups <- function(df, metric, alpha = 0.05, direction = "max") {
  means <- df %>%
    group_by(strategy) %>%
    summarise(mean = mean(.data[[metric]], na.rm = TRUE), .groups = "drop")

  if (direction == "min") {
    means <- means %>% arrange(mean)
  } else {
    means <- means %>% arrange(desc(mean))
  }

  ordered_strategies <- as.character(means$strategy)
  group_map <- setNames(rep(NA_integer_, length(ordered_strategies)), ordered_strategies)
  next_group <- 1L

  assign_groups <- function(strategies) {
    if (length(strategies) <= 1) {
      group_map[strategies] <<- next_group
      next_group <<- next_group + 1L
      return(invisible(NULL))
    }

    best_score <- -Inf
    best_left <- NULL
    best_right <- NULL

    for (split_idx in seq_len(length(strategies) - 1)) {
      left <- strategies[seq_len(split_idx)]
      right <- strategies[(split_idx + 1):length(strategies)]

      left_vals <- df %>% filter(strategy %in% left) %>% pull(.data[[metric]])
      right_vals <- df %>% filter(strategy %in% right) %>% pull(.data[[metric]])
      all_vals <- c(left_vals, right_vals)
      grand_mean <- mean(all_vals, na.rm = TRUE)
      score <- length(left_vals) * (mean(left_vals, na.rm = TRUE) - grand_mean)^2 +
        length(right_vals) * (mean(right_vals, na.rm = TRUE) - grand_mean)^2

      if (score > best_score) {
        best_score <- score
        best_left <- left
        best_right <- right
      }
    }

    split_df <- df %>%
      filter(strategy %in% strategies) %>%
      mutate(sk_partition = ifelse(strategy %in% best_left, "left", "right"))

    split_aov <- aov(as.formula(paste(metric, "~ sk_partition")), data = split_df)
    p_value <- summary(split_aov)[[1]][["Pr(>F)"]][1]

    if (!is.na(p_value) && p_value < alpha) {
      assign_groups(best_left)
      assign_groups(best_right)
    } else {
      group_map[strategies] <<- next_group
      next_group <<- next_group + 1L
    }
    invisible(NULL)
  }

  assign_groups(ordered_strategies)
  letters_map <- setNames(letters[group_map], names(group_map))
  return(letters_map)
}

dados_groups <- dados %>%
  mutate(
    model_name = as.character(models),
    strategy = vapply(model_name, extract_strategy, character(1)),
    detector = vapply(model_name, extract_detector, character(1)),
    strategy_label = strategy_labels[strategy]
  ) %>%
  filter(!is.na(strategy), !is.na(detector))

group_rows <- list()

for (det in unique(dados_groups$detector)) {
  det_df <- dados_groups %>% filter(detector == det)

  for (metric in selected_group_metrics) {
    metric_groups <- scott_knott_groups(
      det_df,
      metric,
      alpha = 0.05,
      direction = metric_direction[[metric]]
    )

    metric_summary <- det_df %>%
      group_by(detector, strategy, strategy_label) %>%
      summarise(
        mean = mean(.data[[metric]], na.rm = TRUE),
        sd = sd(.data[[metric]], na.rm = TRUE),
        .groups = "drop"
      ) %>%
      mutate(
        metric = metric,
        group = unname(metric_groups[strategy]),
        formatted = sprintf("%.3f \\pm %.3f^{%s}", mean, sd, group)
      )

    group_rows[[length(group_rows) + 1]] <- metric_summary
  }
}

stat_groups_long <- bind_rows(group_rows) %>%
  mutate(
    strategy_label = factor(strategy_label, levels = strategy_labels),
    metric = factor(metric, levels = selected_group_metrics)
  ) %>%
  arrange(detector, strategy_label, metric)

write.csv(
  stat_groups_long,
  file.path(PLOTS_DIR, "tables", "statistical_groups_selected_metrics.csv"),
  row.names = FALSE
)

stat_groups_wide <- stat_groups_long %>%
  select(detector, strategy_label, metric, formatted) %>%
  pivot_wider(names_from = metric, values_from = formatted) %>%
  arrange(detector, strategy_label)

latex_lines <- c(
  "\\begin{table}[t]",
  "\\centering",
  "\\caption{Statistical grouping of selected metrics across slicing strategies within each detector. Values are reported as mean $\\pm$ standard deviation across five folds. Different letters within each detector and metric indicate distinct groups according to ANOVA followed by the Scott-Knott test ($\\alpha=0.05$). For RMSE, lower values are better.}",
  "\\resizebox{\\textwidth}{!}{",
  "\\begin{tabular}{llcccccccc}",
  "\\toprule",
  "\\textbf{Detector} & \\textbf{Slicing strategy} & \\textbf{mAP@50} & \\textbf{mAP@[.5:.95]} & \\textbf{Precision} & \\textbf{Recall} & \\textbf{F1-score} & \\textbf{MAE} & \\textbf{RMSE} & \\textbf{Pearson $r$} \\\\",
  "\\midrule"
)

last_detector <- NA_character_
for (i in seq_len(nrow(stat_groups_wide))) {
  row <- stat_groups_wide[i, ]
  if (!is.na(last_detector) && row$detector != last_detector) {
    latex_lines <- c(latex_lines, "\\midrule")
  }
  detector_cell <- if (is.na(last_detector) || row$detector != last_detector) {
    sprintf("\\multirow{4}{*}{%s}", row$detector)
  } else {
    ""
  }
  latex_lines <- c(
    latex_lines,
    sprintf(
      "%s & %s & $%s$ & $%s$ & $%s$ & $%s$ & $%s$ & $%s$ & $%s$ & $%s$ \\\\",
      detector_cell,
      as.character(row$strategy_label),
      row$mAP50,
      row$mAP,
      row$precision,
      row$recall,
      row$fscore,
      row$MAE,
      row$RMSE,
      row$r
    )
  )
  last_detector <- row$detector
}

latex_lines <- c(
  latex_lines,
  "\\bottomrule",
  "\\end{tabular}",
  "}",
  "\\label{tab:statistical_groups_selected_metrics}",
  "\\end{table}"
)

writeLines(
  latex_lines,
  file.path(PLOTS_DIR, "tables", "statistical_groups_selected_metrics.tex")
)

stat_groups_only_wide <- stat_groups_long %>%
  select(detector, strategy_label, metric, group) %>%
  pivot_wider(names_from = metric, values_from = group) %>%
  arrange(detector, strategy_label)

write.csv(
  stat_groups_only_wide,
  file.path(PLOTS_DIR, "tables", "statistical_groups_only_selected_metrics.csv"),
  row.names = FALSE
)

latex_group_lines <- c(
  "\\begin{table}[t]",
  "\\centering",
  "\\caption{Scott-Knott statistical groups for detection, classification, and counting metrics. Grouping was performed within each detector architecture after ANOVA ($\\alpha=0.05$). Equal letters indicate statistically similar strategies within the same detector and metric. For MAE and RMSE, lower values are better; for the remaining metrics, higher values are better.}",
  "\\resizebox{\\textwidth}{!}{",
  "\\begin{tabular}{llcccccccc}",
  "\\toprule",
  "\\textbf{Detector} & \\textbf{Slicing strategy} & \\textbf{mAP@50} & \\textbf{mAP@[.5:.95]} & \\textbf{Precision} & \\textbf{Recall} & \\textbf{F1-score} & \\textbf{MAE} & \\textbf{RMSE} & \\textbf{Pearson $r$} \\\\",
  "\\midrule"
)

last_detector <- NA_character_
for (i in seq_len(nrow(stat_groups_only_wide))) {
  row <- stat_groups_only_wide[i, ]
  if (!is.na(last_detector) && row$detector != last_detector) {
    latex_group_lines <- c(latex_group_lines, "\\midrule")
  }
  detector_cell <- if (is.na(last_detector) || row$detector != last_detector) {
    sprintf("\\multirow{4}{*}{%s}", row$detector)
  } else {
    ""
  }
  latex_group_lines <- c(
    latex_group_lines,
    sprintf(
      "%s & %s & %s & %s & %s & %s & %s & %s & %s & %s \\\\",
      detector_cell,
      as.character(row$strategy_label),
      row$mAP50,
      row$mAP,
      row$precision,
      row$recall,
      row$fscore,
      row$MAE,
      row$RMSE,
      row$r
    )
  )
  last_detector <- row$detector
}

latex_group_lines <- c(
  latex_group_lines,
  "\\bottomrule",
  "\\end{tabular}",
  "}",
  "\\label{tab:statistical_groups_only}",
  "\\end{table}"
)

writeLines(
  latex_group_lines,
  file.path(PLOTS_DIR, "tables", "statistical_groups_only_selected_metrics.tex")
)

cat("Statistical group table written to results/plots/tables/statistical_groups_selected_metrics.*\n")
cat("Simplified group table written to results/plots/tables/statistical_groups_only_selected_metrics.*\n")

# -------------------------------------------------------------------
# Boxplots by metric
for (metrica in names(metricas_label)) {
  cat("Gerando boxplot:", metrica, "\n")
  ylabel <- metricas_label[[metrica]]

  g <- ggplot(dados, aes(x = model_label, y = .data[[metrica]], fill = models)) +
    geom_boxplot(width = 0.6, outlier.shape = 21, outlier.size = 2) +
    geom_jitter(width = 0.12, size = 1.5, alpha = 0.7, color = "black") +
    scale_fill_manual(values = model_colors, drop = FALSE) +
    scale_x_discrete(labels = wrap_model_labels) +
    labs(title = ylabel, x = NULL, y = ylabel) +
    theme_bw(base_size = 13) +
    theme(
      legend.position = "none",
      plot.title = element_text(hjust = 0.5, face = "bold"),
      axis.text.x = element_text(angle = 0, hjust = 0.5, size = 8, lineheight = 0.9),
      panel.grid.minor = element_blank()
    )

  ggsave(
    file.path(PLOTS_DIR, "boxplots", sprintf("%s.png", metrica)),
    g,
    width = 9,
    height = 5,
    dpi = 150
  )
}

graficos <- lapply(names(metricas_label), function(metrica) {
  ggplot(dados, aes(x = model_label, y = .data[[metrica]], fill = models)) +
    geom_boxplot(width = 0.6, outlier.shape = 21, outlier.size = 1.2) +
    scale_fill_manual(values = model_colors, drop = FALSE) +
    scale_x_discrete(labels = wrap_model_labels) +
    labs(title = metricas_label[[metrica]], x = NULL, y = NULL) +
    theme_bw(base_size = 9) +
    theme(
      legend.position = "none",
      plot.title = element_text(hjust = 0.5, face = "bold", size = 9),
      axis.text.x = element_text(angle = 0, hjust = 0.5, size = 5, lineheight = 0.85),
      plot.margin = margin(5.5, 5.5, 14, 5.5),
      panel.grid.minor = element_blank()
    )
})
g_all <- arrangeGrob(grobs = graficos, ncol = 3)
ggsave(file.path(PLOTS_DIR, "boxplots", "_overview.png"), g_all,
       width = 15, height = 12, dpi = 150)

# -------------------------------------------------------------------
# Contagem manual x automatica
graficos_count <- list()
for (net in model_levels) {
  filtrado <- dadosContagem %>% filter(as.character(models) == net)
  if (nrow(filtrado) == 0) {
    next
  }

  rmse_val <- rmse(filtrado$groundtruth, filtrado$predicted)
  mae_val <- mae(filtrado$groundtruth, filtrado$predicted)
  r_val <- cor(filtrado$groundtruth, filtrado$predicted, method = "pearson")
  titulo <- sprintf("%s\nRMSE=%.3f  MAE=%.3f  r=%.3f",
                    model_labels[[net]], rmse_val, mae_val, r_val)
  max_axis <- max(filtrado$groundtruth, filtrado$predicted, na.rm = TRUE) * 1.05
  cor_modelo <- model_colors[[net]]

  g <- ggplot(filtrado, aes(x = groundtruth, y = predicted)) +
    geom_abline(slope = 1, intercept = 0, linetype = "dashed", color = "gray50") +
    geom_point(color = cor_modelo, size = 2.3, alpha = 0.75) +
    geom_smooth(method = "lm", se = TRUE, color = cor_modelo,
                fill = cor_modelo, alpha = 0.15) +
    labs(title = titulo, x = "Manual count (GT)", y = "Predicted count") +
    theme_bw(base_size = 11) +
    theme(plot.title = element_text(size = 9, hjust = 0.5)) +
    coord_cartesian(xlim = c(0, max_axis), ylim = c(0, max_axis))

  ggsave(file.path(PLOTS_DIR, "counting", sprintf("%s.png", net)), g,
         width = 5, height = 5, dpi = 150)
  graficos_count[[net]] <- g
}

if (length(graficos_count) > 0) {
  g_count_all <- arrangeGrob(grobs = graficos_count, ncol = 2)
  ggsave(file.path(PLOTS_DIR, "counting", "_overview.png"), g_count_all,
         width = 10, height = 16, dpi = 150)
}

# -------------------------------------------------------------------
# ANOVA + Tukey HSD by metric
output_file <- "results/anova_all_results_no_detr.txt"
cat("", file = output_file)

run_anova <- function(df, metric, output_file) {
  df_metric <- df %>%
    select(models, all_of(metric)) %>%
    filter(!is.na(.data[[metric]])) %>%
    droplevels()

  if (n_distinct(df_metric$models) < 2) {
    warning("ANOVA skipped for ", metric, ": fewer than two groups.")
    return(invisible(NULL))
  }

  anova_result <- aov(as.formula(paste(metric, "~ models")), data = df_metric)
  anova_summary <- summary(anova_result)

  sink(output_file, append = TRUE)
  cat("\n------------------------------------------------------------\n")
  cat("ANOVA for", metric, "(without DETR)\n")
  print(anova_summary)

  p_value <- anova_summary[[1]][["Pr(>F)"]][1]
  if (!is.na(p_value) && p_value < 0.05) {
    tukey_result <- TukeyHSD(anova_result)
    cat("\nTukey HSD for", metric, "\n")
    print(tukey_result)
  }
  sink()
}

for (metric in names(metricas_label)) {
  run_anova(dados, metric, output_file)
}

graphics.off()
cat("Arquivos gerados em results/plots/ e results/anova_all_results_no_detr.txt\n")
