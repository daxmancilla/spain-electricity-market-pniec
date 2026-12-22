# Electricity demand, prices and renewables in Spain, 2015-2026

Spain's energy and climate plan (PNIEC 2023-2030) sets a target of 81% renewable electricity by 2030. This study uses monthly data from Red Eléctrica, the Spanish system operator, from January 2015 to November 2026 to measure how far the country is from that target, what has happened to the components of the electricity price, and what can be forecast for the next 12 months.

The report (7 pages, in Spanish) is [`informe/Informe_Mercado_Electrico_Dax_Mancilla.pdf`](informe/Informe_Mercado_Electrico_Dax_Mancilla.pdf). Code comments and figure labels are also in Spanish.

## Main results

- The renewable share of generation rose from 35.6% in 2015 to 58.2% in the 12 months to October 2024. It has not grown since: it was 55.7% in the 12 months to November 2026.
- Reaching 81% in 2030 would take 6.2 percentage points a year. Between November 2019 and November 2024, its best period, the share gained 4.2 points a year. At that pace it would be at 73% in 2030.
- Solar output in January-November 2026 was 15.1 TWh higher than in the same months of 2024, but wind and hydro produced 6.8 TWh less and total generation grew by 20.2 TWh. Gas-fired combined cycles rose by 14.7 TWh.
- Balancing and other adjustment services cost 1.4 €/MWh in 2019 and 22.3 €/MWh in 2026, about 20% of the final price.
- In months with a renewable share 10 points higher, the day-ahead price is between 23% and 30% lower, comparing months with similar demand and time of year. This is an association in monthly averages, not a causal estimate.
- Demand is forecast at 263.2 TWh for December 2026 to November 2027, almost the same as in the previous 12 months. The price cannot be forecast a year ahead from its own history: the average out-of-sample error is 66%.

![Renewable share and the 2030 target](resultados/figuras/F5_pniec.png)

![Final electricity price by component](resultados/figuras/F3_precio_componentes.png)

## Data

Monthly national series from [REData](https://www.ree.es/es/datos/apidatos), the public API of Red Eléctrica: demand, generation by technology and components of the final price. The report uses the data available on 22 December 2026. The files are not included here because Red Eléctrica's terms of use do not allow redistribution; `01_descargar_datos.py` downloads them from the API (36 small JSON files). Red Eléctrica revises recent months, so a new download may give slightly different numbers.

The results were checked against published figures: the renewable share for 2024 is the same as Red Eléctrica's (56.8%), the one for 2025 is 0.1 points higher (55.6% against 55.5%) and demand in 2025 is 0.4% higher than in the annual report.

## Method

- Renewable share: generation from the technologies that Red Eléctrica classifies as renewable over total generation, as a 12-month rolling sum. Self-consumption is not included.
- Renewables and price: regression of the log of the monthly day-ahead price on the renewable share, with demand and month and year fixed effects, and Newey-West standard errors. Because gas prices moved sharply within some years, it is repeated without 2021, 2022 and 2026, and with fixed effects for each quarter of each year.
- Forecasts: ETS, automatic ARIMA and the average of both, on logs, against a seasonal naive benchmark. They are evaluated out of sample with a rolling origin: 71 origins from December 2020 to October 2026 and horizons of 1 to 12 months.
- PNIEC: annual pace needed to reach 81% in December 2030 and projection of the paces observed in the past. These projections are not forecasts.

## How to run

Python 3 with `pandas`, and R with:

```r
install.packages(c("data.table", "forecast", "ggplot2", "sandwich", "lmtest"))
```

Then, from the `codigo/` folder:

```
Rscript ejecutar_todo.R
```

The download takes a few minutes because the API is slow, and the rolling-origin evaluation about 12 minutes with 4 cores. Figures are saved in `resultados/figuras/` and the LaTeX tables in `informe/tablas/`. The report compiles with `pdflatex` from the `informe/` folder.

## Repository structure

```
spain-electricity-market-pniec/
├── codigo/
│   ├── ejecutar_todo.R            # runs everything in order
│   ├── 00_config.R                # paths, packages and options
│   ├── 01_descargar_datos.py      # downloads the monthly data from the API
│   ├── 02_preparar_datos.py       # monthly and annual tables, with checks
│   ├── 03_descriptivos.R          # share, technologies, price and regression
│   ├── 04_validacion.R            # out-of-sample comparison of the models
│   ├── 05_pronostico_pniec.R      # 12-month forecast and distance to the target
│   └── 06_tablas_latex.R          # numbers and tables for the report
├── informe/                       # report: LaTeX source, tables and PDF
└── resultados/figuras/
```

## Author

Dax Mancilla. Code under the MIT licence. Source of the data: Red Eléctrica (REData), used here for non-commercial, informative purposes. This is an independent study with no connection to Red Eléctrica.
