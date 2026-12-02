# ensembleweather

Official R SDK for the [Ourea](https://oureawx.com) probabilistic weather API.

[![CI](https://github.com/Ourea-Technologies/ensemble-weather-r/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Ourea-Technologies/ensemble-weather-r/actions/workflows/ci.yml)
[![Security](https://github.com/Ourea-Technologies/ensemble-weather-r/actions/workflows/security.yml/badge.svg?branch=main)](https://github.com/Ourea-Technologies/ensemble-weather-r/actions/workflows/security.yml)
[![CRAN](https://www.r-pkg.org/badges/version/ensembleweather)](https://cran.r-project.org/package=ensembleweather)
[![R >= 4.1](https://img.shields.io/badge/R-%E2%89%A5%204.1-blue)](https://cran.r-project.org/package=ensembleweather)
[![Licence: BSD-2-Clause](https://img.shields.io/badge/licence-BSD--2--Clause-blue)](LICENSE.md)
[![Docs](https://img.shields.io/badge/docs-docs.oureawx.com%2Fr-blue)](https://docs.oureawx.com/r)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/Ourea-Technologies/ensemble-weather-r/badge)](https://scorecard.dev/viewer/?uri=github.com/Ourea-Technologies/ensemble-weather-r)

## Install

```r
install.packages("ensembleweather")
```

## Quickstart

A forecast at any coordinates in the forecast domain (CONUS), with a free
API key. Create an account at https://oureawx.com/register, then make a key
at https://oureawx.com/account, and set it (for example in your
`~/.Renviron`, so it never sits in a script):

```sh
export OUREA_API_KEY=ow_...
```

```r
# A forecast at coordinates and an elevation, with a free API key. A free API
# key gets 1,000 coordinate forecasts a month. Make one at
# https://oureawx.com/account and set it as OUREA_API_KEY; without one this
# example says so and exits 0.
library(ensembleweather)

api_key <- Sys.getenv("OUREA_API_KEY") # free API key, 1,000 coordinate forecasts a month
if (!nzchar(api_key)) {
  cat("point_forecast: set OUREA_API_KEY to your free API key to run this example.\n")
  quit(status = 0)
}

client <- ew_client(api_key = api_key)
forecast <- ew_get_point_forecast(45.3311, -121.6649, elevation_m = 1661, max_hours = 48, client = client)
hours <- forecast$series$timeseries
cat(sprintf("Forecast at %s (%s m), %d hours\n", forecast$location$name, forecast$location$elevation_m, nrow(hours)))
print(hours[, c("valid_time", "temperature_p10", "temperature_p50", "temperature_p90")])
```

This is [`examples/point_forecast.R`](examples/point_forecast.R); CI runs it.
A free key gets **1,000 forecasts by coordinates per UTC calendar month**.
Past that, the call raises an `ensembleweather_error_rate_limited` condition
with `code` `"MONTHLY_QUOTA_EXCEEDED"` (a `429`) until 00:00 UTC on the 1st;
its `retry_after` is the seconds until then. A Pro key is unmetered.

### No key: named locations

No signup and no key: forecasts for named locations (ski areas, passes,
towns) are open to anonymous calls at the Free tier.

```r
# Quickstart: an anonymous forecast for Mt. Hood Meadows, with no API key.
# Prints each of the next 24 hours' temperature as a range (p10-p90) and the
# chance of at least 6 in (15 cm) of snow in the next 24 hours.
library(ensembleweather)

forecast <- ew_forecast(
  "or/mt-hood-meadows",
  units = "imperial",
  prob = ew_chance("snowfall", ">=", 6, "in") # window: the next 24 h
)

cat(forecast$location$name, "\n")
hours <- head(forecast$series$timeseries, 24)
cat(sprintf(
  "%s  %.1f to %.1f °F (p10-p90)\n",
  format(hours$valid_time, "%a %H:%M UTC"), hours$temperature_p10, hours$temperature_p90
), sep = "")

snow <- forecast$probabilities
chance <- if (is.na(snow$value)) "not available" else sprintf("%.0f%%", 100 * snow$value)
cat(sprintf("Chance of at least 6 in of snow in the next 24 h: %s (%d members)\n", chance, snow$members))
```

This is [`examples/quickstart.R`](examples/quickstart.R); CI runs it.

## Authentication

Pass a key to `ew_client()`, or set `OUREA_API_KEY` (for example in your
`~/.Renviron`, so it never sits in a script):

```r
Sys.setenv(OUREA_API_KEY = "ow_...")          # or: client <- ew_client(api_key = "ow_...")
forecast <- ew_get_point_forecast(45.3311, -121.6649, elevation_m = 1661)
```

- **Anonymous** (no key): forecasts, current conditions and alerts for named
  locations at the Free tier, plus search and the catalog.
- **Free key**: the same, with your own rate-limit budget, plus 1,000
  forecasts by coordinates (`ew_get_point_forecast()`) per UTC calendar
  month, shared by the account's keys. Past that, `429
  MONTHLY_QUOTA_EXCEEDED` until the month turns. A key on a Plus or Founder
  account is a Free key for this allowance.
- **Plus key**: adds the snow trend (`ew_snow_trend()`, each recent run's
  daily snowfall) and the members' plume detail.
- **Pro key**: the 15-day horizon, unmetered forecasts by coordinates,
  current conditions and alerts at coordinates (`ew_get_point_current()`,
  `ew_get_point_alerts()`), every member's values, per-model statistics and
  past runs.

Get a key: create an account at https://oureawx.com/register, then make a
key at https://oureawx.com/account. See
[pricing](https://oureawx.com/pricing). The key is sent only as
`X-API-Key`, only to the API's own host, and never on the open routes
(search, catalog detail, attribution, composition), so those share the edge cache with
everyone; `ew_client(send_key_on_open_routes = TRUE)` attributes every
request to your key instead. The key never appears in printed output, logs
or error messages.

## Probabilities, not single numbers

Every forecast value is a distribution computed by the server from the full
ensemble. Ask for the **chance** of crossing a threshold with `ew_chance()`:

```r
forecast <- ew_forecast("or/mt-hood-meadows", prob = list(
  ew_chance("snowfall", ">=", 12, "in", window = 72), # P(0-72 h snowfall >= 12 in)
  ew_chance("temperature", "<=", 32, "degF", window = c(6, 18), aggregation = "all")
))
forecast$probabilities # in your order (matched by `term`): term, variable, op, threshold,
                       # unit, window_start_hours, window_end_hours, aggregation, from, to,
                       # members, value (the probability), null_reason
```

For a **storm total**, ask for the window total's distribution with
`ew_total()`:

```r
forecast <- ew_forecast("or/mt-hood-meadows", totals = ew_total("snowfall", 72))
forecast$window_totals[, c("variable", "p10", "p50", "p90", "unit", "null_reason")] # NA + reason
```

Read **quantiles** straight from the hourly tibble, `$series$timeseries`;
`_p50` is the median, not "the forecast":

```r
forecast$series$timeseries[, c("valid_time", "temperature_p10", "temperature_p50", "temperature_p90")]
```

`members = TRUE` adds every member's values to each hour; `members = "plume"`
serves them in columns instead (`$series$plume`), the shape a plume chart
draws from.

The package never sums, averages or interpolates quantiles, and never
derives a probability from them: the sum of hourly medians is not the median
total. A threshold you give in another unit is converted exactly into the
request's units before sending; response values are never converted. More in
[Probabilities](https://docs.oureawx.com/concepts/probabilities).

## Snow, rankings and maps

```r
ew_explore("snow_5d", state = "or", type = "ski_area")  # ranked by a metric, every page
ew_search("hood", sort = "snow_5d", near = c(45.33, -121.66)) # name matches, ranked
ew_season("or/mt-hood-meadows")         # observed season to date, against normal
ew_snow_trend("or/mt-hood-meadows")     # each recent run's daily snowfall (Plus or Pro)
ew_snowpack("or/mt-hood-meadows")       # modelled snowpack and layers (beta)
ew_snowpack_plume("or/mt-hood-meadows") # the members' snow depth (beta)
ew_composition()                        # the models and members served now
ew_alert_outlines(classes = "winter", bbox = c(-125, 41, -116, 49)) # GeoJSON
ew_avalanche_zones()                    # GeoJSON, with each zone's danger rating
```

`near` and `bbox` take numbers (`c(lat, lon)`, `c(west, south, east,
north)`), never a pre-formatted string. The two GeoJSON routes return the
`FeatureCollection` exactly as the API sends it, for a map library.

## Names that differ from the API's JSON

A JSON field that repeats a word of the object holding it would read twice
(`forecast$forecast`, `current$current`, `probability$probability`), so the
package names it differently. There is one table for every Ourea SDK
(ensemble-weather-spec BEHAVIOR.md 3.0), and the decoder maps the names.
Every other field keeps its JSON name, and the GeoJSON routes are passed
through untouched: an avalanche zone's `properties$forecast_url` stays
`forecast_url`. In a tibble, a nested object's fields are columns named
`<field>_<name>` (`precipitation_type_type`, `explore_value`).

| Type | JSON field | R name |
|---|---|---|
| `ForecastResponse` | `forecast` | `series` |
| `ForecastResponse` | `elevation_forecasts` | `elevations` |
| `CurrentResponse` | `current` | `now` |
| `CurrentConditions` | `condition` | `code` |
| `CurrentConditions` | `condition_text` | `text` |
| `CurrentConditions` | `condition_icon` | `icon` |
| `CurrentConditions.station` | `station_id` | `id` |
| `ProbabilityResult` | `probability` | `value` |
| `ProbabilityThresholds` | `daily_precipitation_probability` | `daily_precipitation` |
| `ProbabilityThresholds` | `daily_precipitation_occurrence_probability` | `daily_precipitation_occurrence` |
| `ProbabilityThresholds` | `daily_snow_probability` | `daily_snow` |
| `WindowTotal` | `window_start_hours` | `start_hours` |
| `WindowTotal` | `window_end_hours` | `end_hours` |
| `TimeSeriesPoint.members[]` | `members` | `items` |
| `MemberForecast` | `member_id` | `id` |
| `MemberPlume` | `members` | `pool` |
| `AlertsResponse` | `alerts` | `items` |
| `AlertsResponse` | `alert_count` | `count` |
| `LocationsResponse` | `locations` | `items` |
| `NearbyLocationsResponse` | `location` | `origin` |
| `NearbyLocationsResponse` | `locations` | `items` |
| `NearbyPointResponse` | `locations` | `items` |
| `RunsResponse` | `runs` | `items` |
| `ElevationForecast` | `elevation` | `height` |
| `ElevationSummary` | `elevation` | `height` |
| `SnowTrendResponse.elevation` | `elevation` | `height` |
| `PublicCatalogElevation` | `elevation_m` | `height_m` |
| `PublicCatalogStation` | `source_station_id` | `source_id` |
| `PublicCatalogStation` | `station_status` | `status` |
| `PublicCatalogStation` | `station_url` | `url` |
| `PublicCatalogNearbyStation` | `station_status` | `status` |
| `CatalogTemplateSummary` | `template_variant` | `variant` |
| `CatalogResolvedEntry` | `resolved_locale` | `locale` |
| `SensorObservation` | `observation_time` | `observed_at` |
| `PassHour` | `snow_level_above_pass` | `snow_level_margin` |
| `PassStatusSegment` | `status` | `state` |
| `PassStatusSegment` | `status_text` | `text` |
| `AvalancheForecast` | `forecast_url` | `url` |
| `SeasonTotal` | `total` | `amount` |
| `SnowTrendDay` | `snow` | `amount` |
| `ErrorResponse` | `error` | the error condition's `code` |

## More examples

| Example | Shows |
|---|---|
| [`point_forecast.R`](examples/point_forecast.R) | the quickstart above: a forecast at coordinates and an elevation (free key from `OUREA_API_KEY`) |
| [`quickstart.R`](examples/quickstart.R) | a named location, anonymous (no key) |
| [`chance_of_snow.R`](examples/chance_of_snow.R) | several `prob` terms in one call, with windows and member counts |
| [`storm_total.R`](examples/storm_total.R) | `totals` window distributions for precipitation and snowfall |
| [`search_and_catalog.R`](examples/search_and_catalog.R) | search, then page through the catalog with the cursor |
| [`current_and_alerts.R`](examples/current_and_alerts.R) | current conditions and active alerts for a location |
| [`error_handling.R`](examples/error_handling.R) | `PRO_REQUIRED` on a Pro-only option (`models = TRUE`), recognising `MONTHLY_QUOTA_EXCEEDED`, an out-of-coverage error by its class; reading rate-limit state |
| [`units.R`](examples/units.R) | the same forecast in metric and imperial |
| [`explore_and_season.R`](examples/explore_and_season.R) | ski areas ranked by the next 5 days' snow, then the leader's season to date |

## Errors, retries and rate limits

Every error is a classed condition inheriting from `ensembleweather_error`,
with one class per category: `ensembleweather_error_authentication`,
`_permission`, `_not_found`, `_invalid_request`, `_outside_coverage`,
`_rate_limited`, `_unavailable`, `_connection` (no response at all),
`_usage` (refused before sending) and `_unexpected_response`. API errors
carry `status`, `code` (the API's string, verbatim), `request_id`, `doc_url`,
`param` (on a 400 about one parameter), `nearest_location` (on an anonymous
coordinate request refused with `PRO_REQUIRED` near a named location) and
`retry_after`:

```r
tryCatch(
  ew_get_point_forecast(45.0, 10.0),
  ensembleweather_error_outside_coverage = function(cnd) message(cnd$code)
)
```

Connection errors, 429, 502, 503 and 504 are retried up to `max_retries`
(default 2) with full-jitter backoff, honouring `Retry-After` (on 429, 503
and 504) up to 60 s. A longer `Retry-After`, such as the one on
`MONTHLY_QUOTA_EXCEEDED`, is raised at once rather than waited out.
Nothing else is retried. `ew_rate_limit(result)` (or `ew_rate_limit(client)`)
returns the rate-limit state the server reported (`limit`, `remaining`,
`reset`, `policy`); the package never hard-codes limits.

Responses are cached in memory by `ETag` (256 entries, 32 MiB) and
revalidated on every call, so an unchanged forecast costs a `304`. Use
`ew_client(cache = FALSE)` to turn it off, or pass `ew_memory_cache()` or a
`cachem` cache to share one.

## Documentation

- Guides: https://docs.oureawx.com
- This SDK's guide: https://docs.oureawx.com/r
- API reference: the help pages (`?ew_forecast`)
- The OpenAPI contract: [ensemble-weather-spec](https://github.com/Ourea-Technologies/ensemble-weather-spec/blob/main/openapi/v1/openapi.yaml)
  (a pinned copy is in [`spec/`](spec/))
- Citing: `citation("ensembleweather")`

This SDK targets API contract **v1**.

## Supported versions

R 4.1 and later. CI tests the current release and the previous release
(oldrel) on Linux, macOS and Windows. Runtime dependencies: httr2, tibble,
rlang, cli and jsonlite.

## Contributing and community

This SDK is open source and we want it to be the best weather package in R.
Bug reports, feature requests, docs fixes and pull requests are all welcome,
including small ones.

- **Report a bug**: open a [bug report](https://github.com/Ourea-Technologies/ensemble-weather-r/issues/new?template=bug_report.yml).
- **Request a feature** or an API capability: open a [feature request](https://github.com/Ourea-Technologies/ensemble-weather-r/issues/new?template=feature_request.yml).
- **Ask a question or share what you built**: open an [issue](https://github.com/Ourea-Technologies/ensemble-weather-r/issues).
- **Contribute code or docs**: read [CONTRIBUTING.md](.github/CONTRIBUTING.md) and look for
  [`good first issue`](https://github.com/Ourea-Technologies/ensemble-weather-r/labels/good%20first%20issue)s.
- **Security issues**: never in public issues; see [SECURITY.md](SECURITY.md).

Licensed under the [BSD-2-Clause licence](LICENSE.md), Copyright (c) 2026 Ourea Technologies.
