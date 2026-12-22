# Previsión a 12 meses con el modelo de menor error de cada serie y distancia al objetivo del PNIEC.
source("00_config.R")
d <- cargar()
val <- fread(file.path(dir_datos, "validacion_resumen.csv"))
mejor <- val[modelo != "ingenuo", .SD[which.min(rmse)], by = serie]
print(mejor)

ajustar <- function(x, modelo) {
  y <- log(serie(x))
  fe <- forecast(ets(y), h = H, level = 80); fa <- forecast(auto.arima(y, stepwise = FALSE, approximation = FALSE), h = H, level = 80)
  cat("  ETS:", fe$method, "| ARIMA:", as.character(fa$model), "| Ljung-Box ARIMA p =", round(Box.test(residuals(fa), lag = 24, type = "Ljung-Box", fitdf = length(coef(fa$model)))$p.value, 3), "\n")
  toma <- function(k) switch(modelo, ets = as.numeric(fe[[k]]), arima = as.numeric(fa[[k]]), combinada = (as.numeric(fe[[k]]) + as.numeric(fa[[k]])) / 2)
  data.table(prev = exp(toma("mean")), inf = exp(toma("lower")), sup = exp(toma("upper")))
}
fechas <- seq(max(d$fecha), by = "month", length.out = H + 1)[-1]
col <- c(demanda = "demanda_gwh", precio = "p_diario", cuota = "cuota_renovable")
prev <- rbindlist(lapply(names(col), function(s) {
  cat(s, "\n"); cbind(serie = s, fecha = fechas, ajustar(d[[col[s]]], mejor[serie == s, modelo]))
}))
fwrite(prev, file.path(dir_datos, "prevision.csv"))
print(prev, digits = 4)
dem_prev <- prev[serie == "demanda", sum(prev)]; dem_obs <- sum(tail(d$demanda_gwh, 12))
cat(sprintf("Demanda 12 meses: observada %.1f TWh, prevista %.1f TWh (%.1f %%)\n", dem_obs / 1e3, dem_prev / 1e3, 100 * (dem_prev / dem_obs - 1)))

# El precio no se dibuja: a un año el intervalo es tan ancho que la previsión no informa
titulos <- c(demanda = "Demanda (GWh al mes)", cuota = "Cuota renovable (%)")
obs <- rbindlist(lapply(names(titulos), function(s) data.table(serie = s, fecha = d$fecha, y = d[[col[s]]])))[fecha >= "2022-01-01"]
obs[, panel := factor(titulos[serie], levels = titulos)]; gp <- prev[serie %in% names(titulos)][, panel := factor(titulos[serie], levels = titulos)]
g <- ggplot() + geom_ribbon(data = gp, aes(fecha, ymin = inf, ymax = sup), fill = "#2a78d6", alpha = 0.2) +
  geom_line(data = obs, aes(fecha, y), colour = "#333333") + geom_line(data = gp, aes(fecha, prev), colour = "#2a78d6", linewidth = 0.9) +
  facet_wrap(~panel, scales = "free_y", ncol = 1) +
  labs(title = "Previsión de diciembre de 2026 a noviembre de 2027", subtitle = "Observado en gris, previsión en azul e intervalo del 80 %", x = NULL, y = NULL,
       caption = "Fuente: elaboración propia con datos de Red Eléctrica (REData).") + tema
guardar(g, "F4_prevision", alto = 4.8)

# Distancia al PNIEC, con la cuota de los últimos 12 meses
d[, cuota12 := 100 * frollsum(renovable_gwh, 12) / frollsum(generacion_gwh, 12)]
hoy <- tail(d$cuota12, 1); f_hoy <- max(d$fecha); fin <- as.Date("2030-12-01"); anios <- as.numeric(fin - f_hoy) / 365.25
en <- function(f) d[fecha == as.Date(f), cuota12]
ritmos <- data.table(
  caso = c("Necesario para el 81 %", "Ritmo de nov. 2019 a nov. 2024", "Ritmo de nov. 2019 a nov. 2026", "Ritmo de nov. 2024 a nov. 2026"),
  ritmo = c((OBJETIVO_PNIEC - hoy) / anios, (en("2024-11-01") - en("2019-11-01")) / 5, (hoy - en("2019-11-01")) / 7, (hoy - en("2024-11-01")) / 2))
ritmos[, cuota_2030 := hoy + ritmo * anios]
cat(sprintf("Cuota 12 meses hasta %s: %.1f %%. Quedan %.2f años.\n", f_hoy, hoy, anios)); print(ritmos, digits = 3)
fwrite(ritmos, file.path(dir_datos, "ritmos_pniec.csv"))

lin <- ritmos[, .(fecha = c(f_hoy, fin), y = c(hoy, cuota_2030)), by = caso]; lin[, caso := factor(caso, levels = ritmos$caso)]
g <- ggplot(d[!is.na(cuota12)], aes(fecha, cuota12)) + geom_hline(yintercept = OBJETIVO_PNIEC, linetype = 3, colour = "#777777") +
  geom_line(linewidth = 0.9, colour = "#333333") + geom_line(data = lin, aes(fecha, y, colour = caso), linewidth = 0.9) +
  geom_text(data = lin[fecha == fin], aes(fecha, y, label = num(y, 0), colour = caso), hjust = -0.25, size = 3.2, show.legend = FALSE) +
  scale_colour_manual(values = c("#d03b3b", "#1b7a5a", "#2a78d6", "#eda100"), name = NULL) + guides(colour = guide_legend(nrow = 2)) +
  scale_x_date(limits = c(as.Date("2015-12-01"), as.Date("2031-06-01"))) +
  labs(title = "Cuota renovable y objetivo del PNIEC para 2030", subtitle = "Suma móvil de 12 meses, en %. Las líneas de color prolongan distintos ritmos anuales", x = NULL, y = NULL,
       caption = "Fuente: elaboración propia con datos de Red Eléctrica (REData) y PNIEC 2023-2030.") + tema
guardar(g, "F5_pniec", alto = 4.6)
