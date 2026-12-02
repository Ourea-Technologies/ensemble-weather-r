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
