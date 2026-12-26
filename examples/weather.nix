{ pkgs, restnish }:
let
  # Open-Meteo forecast OpenAPI, redistributed under CC BY 4.0; its info block carries attribution and license.
  forecastSpec = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/open-meteo/open-meteo/6bf4270f347982503b41a5aea45f268d9a14d0fb/openapi/forecast.yml";
    hash = "sha256-Gc+LQxdKZ9GWR3LlZvp9Q4u00KDYEKdaHweixx1CoGY=";
  };
in
restnish.lib.mkClient {
  inherit pkgs;
  name = "weather";
  promote = "forecast";
  specs.forecast = forecastSpec;
  settings.apis.forecast.base_url = "https://api.open-meteo.com";
}
