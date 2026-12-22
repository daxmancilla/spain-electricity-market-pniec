# Validación fuera de muestra con origen móvil: en cada mes se estima con lo conocido hasta entonces
# y se predicen los 12 meses siguientes. Compara cuatro modelos en tres series.
source("00_config.R")
library(parallel)
d <- cargar()

# Las tres series se modelan en logaritmos: demanda y precio son positivos y la cuota queda lejos de 100.
series <- list(demanda = d$demanda_gwh, precio = d$p_diario, cuota = d$cuota_renovable)
n <- nrow(d)
primer_origen <- which(d$mes == "2020-12")
origenes <- primer_origen:(n - 1)

evaluar <- function(tarea) {
  suppressPackageStartupMessages(library(forecast))
  x <- ts(log(series[[tarea$serie]]), start = c(2015, 1), frequency = 12)
  o <- tarea$origen
  entrena <- subset(x, end = o)
  h <- min(H, length(x) - o)
  p <- list(
    ingenuo = as.numeric(snaive(entrena, h = h)$mean),
    ets     = as.numeric(forecast(ets(entrena), h = h)$mean),
    arima   = as.numeric(forecast(auto.arima(entrena), h = h)$mean)
  )
  p$combinada <- (p$ets + p$arima) / 2
  real <- exp(as.numeric(x)[(o + 1):(o + h)])
  do.call(rbind, lapply(names(p), function(m)
    data.frame(serie = tarea$serie, origen = o, h = seq_len(h), modelo = m, prev = exp(p[[m]]), real = real)))
}

tareas <- unlist(lapply(names(series), function(s) lapply(origenes, function(o) list(serie = s, origen = o))), recursive = FALSE)
cl <- makeCluster(max(1, min(4, detectCores() - 2)))
clusterExport(cl, c("series", "H"))
res <- rbindlist(parLapplyLB(cl, tareas, evaluar))
stopCluster(cl)
res[, error := prev - real]
fwrite(res, file.path(dir_datos, "validacion.csv"))

resumen <- res[, .(rmse = sqrt(mean(error^2)), mae = mean(abs(error)), mape = 100 * mean(abs(error / real)), sesgo = mean(error), n = .N), by = .(serie, modelo)]
print(resumen[order(serie, rmse)])
print(dcast(res[h %in% c(1, 3, 6, 12), .(mape = 100 * mean(abs(error / real))), by = .(serie, modelo, h)], serie + modelo ~ h, value.var = "mape"), digits = 3)
fwrite(resumen, file.path(dir_datos, "validacion_resumen.csv"))
