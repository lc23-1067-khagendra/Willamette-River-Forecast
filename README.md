# Forecasting the Willamette River

How much water will be in the Willamette River at Portland next year? I used 54 years of monthly data to compare three forecasting models in R.

![Three forecasts against actual flow](forecast_vs_actual.png)

## Main result

A regression that uses rainfall was the most accurate. On a year the models had not seen, its average error was **14% lower** than the benchmark.

| Model | Average error (MAE, cfs) | RMSE (cfs) |
|---|---|---|
| **Rain regression** | **9,295** | **11,603** |
| Seasonal naive (benchmark) | 10,764 | 15,513 |
| ARIMA | 11,086 | 16,428 |

cfs = cubic feet per second

**Important:** the regression was given the rain that actually fell in the test year. In real life you would have to forecast the rain too, so it would do worse than this.

## What I found

- **Rain explains a lot.** Rainfall and month together explain about 77% of the change in flow (R² = 0.77). In the same month, 1 mm more rain goes with about 268 cfs more flow.
- **Every model guessed too high from January to March 2026.** River flow was much lower than the winter before, and the benchmark and ARIMA carry last year forward.
- **ARIMA did not beat the simple benchmark.** It also left a pattern in its errors (Ljung-Box p < 0.001), so it missed something.

![Monthly flow since 1972](flow_history.png)

## Data

| | Source | Details |
|---|---|---|
| River flow | [USGS gauge 14211720](https://waterdata.usgs.gov/monitoring-location/USGS-14211720) | Daily flow, averaged to months |
| Rainfall | [NOAA Global Summary of the Month](https://www.ncei.noaa.gov/data/gsom/access/USW00024229.csv) | Portland International Airport, mm |

There are 648 months, from October 1972 to September 2026. The models were trained on the first 636 and tested on the last 12.

## Methods

1. Averaged daily flow to months and joined it with monthly rainfall.
2. Used KPSS-based tests to check for trend and seasonality.
3. Fit a seasonal naive model, a regression on rainfall with month effects, and an ARIMA model, `ARIMA(2,0,0)(1,1,0)[12]`.
4. Compared all three on the 12 months they had not seen.

## Limits and next steps

- The test covers only one year, and river flow that winter was low.
- One airport stands in for rain over the whole river basin.
- The newest USGS values are provisional and may change slightly.
- Next, I would add last month's rain and mountain snowpack, and use forecast rain in place of actual rain.

## Run it

```r
install.packages(c("fpp3", "readr", "urca", "dataRetrieval"))
source("forecast.R")
```

The script uses the two saved data files if they are there and downloads them if not. It saves the two charts and the results table, `accuracy.csv`.

---

Khagendra Pariyar, biology major at Lewis & Clark College. This was my final project for ECON 203, Business and Economic Forecasting, Fall 2026.
