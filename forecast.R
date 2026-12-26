# Forecasting monthly flow of the Willamette River at Portland, Oregon
# Khagendra Pariyar, ECON 203 final project, Fall 2026
#
# Compares three models on a held-out year (Oct 2025 - Sep 2026):
#   1. Seasonal naive (benchmark)
#   2. Linear regression on monthly rainfall, with month effects
#   3. ARIMA

library(fpp3)
library(readr)

# ---- 1. Data ----

# River flow: USGS gauge 14211720, daily flow averaged to months.
# Uses the saved copy if there is one, so results stay the same.
flow_file <- "willamette_monthly.csv"

if (!file.exists(flow_file)) {
  library(dataRetrieval)
  readNWISdv(siteNumbers = "14211720", parameterCd = "00060",
             startDate = "1972-10-01", endDate = "2026-09-30",
             override_error = TRUE) |>
    renameNWISColumns() |>
    mutate(Month = yearmonth(Date)) |>
    group_by(Month) |>
    summarise(flow_cfs = mean(Flow, na.rm = TRUE)) |>
    write_csv(flow_file)
}

wil <- read_csv(flow_file, show_col_types = FALSE) |>
  mutate(Month = yearmonth(Month)) |>
  select(Month, flow_cfs)

# Rainfall: NOAA monthly total at Portland International Airport, in mm
rain_file <- "portland_rain_monthly.csv"

if (!file.exists(rain_file)) {
  read_csv("https://www.ncei.noaa.gov/data/gsom/access/USW00024229.csv",
           show_col_types = FALSE) |>
    mutate(Month = yearmonth(ym(DATE))) |>
    select(Month, prcp_mm = PRCP) |>
    write_csv(rain_file)
}

rain <- read_csv(rain_file, show_col_types = FALSE) |>
  mutate(Month = yearmonth(Month))

dat <- wil |>
  left_join(rain, by = "Month") |>
  as_tsibble(index = Month)

# Data checks
stopifnot(nrow(dat) == 648, !anyNA(dat), !has_gaps(dat)$.gaps)

# ---- 2. Training and test sets ----

train <- dat |> filter(Month < yearmonth("2025 Oct"))
test  <- dat |> filter(Month >= yearmonth("2025 Oct"))

# ---- 3. Unit root tests ----

# These decide whether the series need differencing
train |> features(flow_cfs, unitroot_ndiffs) |> print()
train |> features(flow_cfs, unitroot_nsdiffs) |> print()
train |> features(prcp_mm, unitroot_ndiffs) |> print()

# ---- 4. Models ----

fit_snaive <- train |> model(snaive = SNAIVE(flow_cfs))
fit_reg    <- train |> model(regression = TSLM(flow_cfs ~ prcp_mm + season()))
fit_arima  <- train |> model(arima = ARIMA(flow_cfs))

report(fit_reg)
report(fit_arima)

# ---- 5. Forecasts for the test year ----

fc_snaive <- fit_snaive |> forecast(h = 12)
fc_arima  <- fit_arima  |> forecast(h = 12)

# The regression uses the rain that actually fell in the test year,
# so it is an ex-post forecast and not a true ahead-of-time one.
fc_reg <- fit_reg |> forecast(new_data = test)

results <- bind_rows(
  accuracy(fc_snaive, dat),
  accuracy(fc_reg, dat),
  accuracy(fc_arima, dat)
) |>
  select(.model, MAE, RMSE) |>
  arrange(MAE)

print(results)
write_csv(results, "accuracy.csv")

# ---- 6. Residual check ----

# A small p-value means some pattern is left that ARIMA did not catch
augment(fit_arima) |> features(.innov, ljung_box, lag = 24, dof = 3) |> print()

# ---- 7. Figures ----

p1 <- autoplot(dat, flow_cfs) +
  labs(title = "Willamette River at Portland: monthly mean flow, 1972-2026",
       x = "Month", y = "Flow (cubic feet per second)")

fc_all <- bind_rows(
  as_tibble(fc_snaive) |> select(.model, Month, .mean),
  as_tibble(fc_reg)    |> select(.model, Month, .mean),
  as_tibble(fc_arima)  |> select(.model, Month, .mean)
) |>
  mutate(Month = as.Date(Month),
         .model = recode(.model, snaive = "Seasonal naive",
                         regression = "Rain regression", arima = "ARIMA"))

actual <- as_tibble(test) |> mutate(Month = as.Date(Month))

p2 <- ggplot(fc_all, aes(Month, .mean, colour = .model)) +
  geom_line(data = actual, aes(Month, flow_cfs), colour = "black", linewidth = 1.2) +
  geom_line(linewidth = 0.8) +
  scale_colour_manual(values = c("Rain regression" = "#d95f02",
                                 "Seasonal naive" = "#1b9e77",
                                 "ARIMA" = "#7570b3")) +
  labs(title = "Three forecasts against actual flow, Oct 2025 - Sep 2026",
       subtitle = "Black line: actual flow", x = "Month",
       y = "Flow (cubic feet per second)", colour = "Model")

ggsave("flow_history.png", p1, width = 9, height = 4.5, dpi = 150)
ggsave("forecast_vs_actual.png", p2, width = 9, height = 4.5, dpi = 150)
