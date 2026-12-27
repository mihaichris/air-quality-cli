# Aer, a menu bar app for air quality and pollen

<img src="../docs/mac-app.png" width="320" alt="The Aer panel on 29 August 2026 in Bucharest: ragweed very high, air index 27">

Aer puts the European Air Quality Index for your location in the macOS menu bar. Pick your allergies, and when one of
those pollens is high today, its name replaces the number. The interface is in Romanian.

- **One number, then what matters:** the pollutant that sets the index now and how the index changes in the next 12 hours.
- **Your pollen only:** ragweed, mugwort, grass, birch and alder, today and the next days.
- **One alert a day at most**, off by default.
- **No account and no tracking.** Coordinates are rounded to about 11 km before they are saved or sent to Open-Meteo. If you
  use your location, Apple's geocoder receives your position to find the city name.

Requires macOS 14 or later.

## Build

```bash
cd mac-app
swift test
scripts/build.sh   # creates build/Aer.app
```

`AER_LIVE=1 swift test` also runs the tests that need the network. `scripts/preview.sh` redraws the picture above.

The app has an ad-hoc signature and is not notarized, so macOS blocks a downloaded copy. A copy you build yourself opens
normally.

## Data

Forecasts come from [CAMS](https://atmosphere.copernicus.eu/) through [Open-Meteo](https://open-meteo.com/), licensed
under CC BY 4.0. The free API is for non-commercial use. Pollen data covers Europe only.

Pollen levels use the [MeteoSwiss classes](https://www.meteoswiss.admin.ch/dam/jcr:43b4f361-8bc1-4af7-a232-c126de0f2f80/Belastungsklassen-der-allergenen-Pollenarten_E.pdf)
for the daily mean. The values come from a model with a resolution of about 11 km in Europe and 45 km elsewhere, not from
a sensor on your street, and they are not medical advice.
