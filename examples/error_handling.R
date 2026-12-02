# Catching errors by their class, reading their fields, and reading the
# rate-limit state the server reported. Runs with or without OUREA_API_KEY (a
# free API key, 1,000 coordinate forecasts a month).
library(ensembleweather)

# A Pro-only option: per-model statistics. A free key or no key gets
# 403 PRO_REQUIRED; a Pro key gets the forecast.
tryCatch(
  {
    ew_forecast("or/mt-hood-meadows", models = TRUE)
    cat("models: served (a Pro key)\n")
  },
  ensembleweather_error_permission = function(cnd) cat("needs Pro:", cnd$code, "\n")
)

# A forecast by coordinates. A free key has 1,000 a month; past that the API
# answers 429 MONTHLY_QUOTA_EXCEEDED until 00:00 UTC on the 1st, and
# retry_after is the seconds until then. With no key it is PRO_REQUIRED, and
# may name a nearby location that needs no key.
tryCatch(
  {
    ew_get_point_forecast(45.33, -121.67)
    cat("coordinates: served\n")
  },
  ensembleweather_error_rate_limited = function(cnd) {
    if (identical(cnd$code, "MONTHLY_QUOTA_EXCEEDED")) {
      cat("monthly coordinate allowance used up; resets in", cnd$retry_after, "s\n")
    } else {
      cat("rate limited; retry after", cnd$retry_after, "s\n")
    }
  },
  ensembleweather_error_permission = function(cnd) {
    near <- cnd$nearest_location
    if (is.null(near)) {
      cat("no key:", cnd$code, "\n")
    } else {
      cat("no key: try", near$url, "without a key\n")
    }
  }
)

# Coordinates outside the forecast domain (CONUS). Without a key the server
# answers PRO_REQUIRED first.
tryCatch(
  ew_get_point_forecast(45.0, 10.0),
  ensembleweather_error_outside_coverage = function(cnd) cat("outside coverage:", cnd$code, "\n"),
  ensembleweather_error_permission = function(cnd) cat("no key:", cnd$code, "\n")
)

# Every API error carries the status, the code (verbatim) and a request id.
tryCatch(
  ew_forecast("or/no-such-place"),
  ensembleweather_error_not_found = function(cnd) {
    cat(cnd$status, cnd$code, "request id:", if (is.null(cnd$request_id)) "none" else cnd$request_id, "\n")
    if (!is.null(cnd$doc_url)) cat("see", cnd$doc_url, "\n")
  },
  ensembleweather_error_rate_limited = function(cnd) cat("rate limited; retry after", cnd$retry_after, "s\n"),
  ensembleweather_error = function(cnd) cat("other error:", conditionMessage(cnd), "\n")
)

# Rate-limit state is what the server reported on the last response. It is
# absent on anonymous responses the edge cache may share between callers.
forecast <- ew_forecast("or/mt-hood-meadows")
limit <- ew_rate_limit(forecast)
if (is.null(limit)) {
  cat("rate limit: not reported on this (edge-cacheable) response\n")
} else {
  cat(sprintf("rate limit: %s of %s left, resets in %s s\n", limit$remaining, limit$limit, limit$reset))
}
