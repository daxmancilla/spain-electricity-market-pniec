# Evolución de la demanda, la generación y el precio, y relación entre renovables y precio.
source("00_config.R")
d <- cargar()
a <- fread(file.path(dir_datos, "anual.csv"), encoding = "UTF-8")
movil <- function(x, w = rep(1, length(x))) frollsum(x * w, 12) / frollsum(w, 12)
d[, `:=`(demanda12 = frollsum(demanda_gwh, 12) / 1000,
         cuota12 = 100 * frollsum(renovable_gwh, 12) / frollsum(generacion_gwh, 12),
         mes_n = factor(month(fecha)), anio = factor(year(fecha)), trim = factor(paste(year(fecha), quarter(fecha))))]

# Figura 1. Cuota renovable, suma móvil de 12 meses
g <- ggplot(d[!is.na(cuota12)], aes(fecha, cuota12)) + geom_line(colour = "#1b7a5a", linewidth = 0.9) +
  labs(title = "Cuota renovable en la generación eléctrica", subtitle = "Suma móvil de 12 meses, en %", x = NULL, y = NULL,
       caption = "Fuente: elaboración propia con datos de Red Eléctrica (REData).") + tema
guardar(g, "F1_cuota_renovable")

# Figura 2. Generación por tecnología
tec <- c(eolica = "Eólica", solar_fv = "Solar fotovoltaica", hidraulica = "Hidráulica", nuclear = "Nuclear",
         ciclo_combinado = "Ciclo combinado", carbon = "Carbón")
largo <- melt(d, id.vars = "fecha", measure.vars = names(tec))
largo[, valor12 := frollsum(value, 12) / 1000, by = variable]
largo[, tecnologia := factor(tec[as.character(variable)], levels = tec)]
g <- ggplot(largo[!is.na(valor12)], aes(fecha, valor12, colour = tecnologia)) + geom_line(linewidth = 0.8) +
  scale_colour_manual(values = c("#2a78d6", "#eda100", "#1baf7a", "#8a5cd1", "#e0702d", "#555555"), name = NULL) +
  labs(title = "Generación por tecnología", subtitle = "Suma móvil de 12 meses, en TWh", x = NULL, y = NULL,
       caption = "Fuente: elaboración propia con datos de Red Eléctrica (REData).") + tema
guardar(g, "F2_tecnologias", alto = 4.4)

# Figura 3. Componentes del precio final por año
comp <- c(p_diario = "Mercado diario", p_ajuste = "Servicios de ajuste", p_resto = "Capacidad, intradiario y otros")
a[, p_resto := p_final - p_diario - p_ajuste]
l <- melt(a, id.vars = "anio", measure.vars = names(comp))
l[, componente := factor(comp[as.character(variable)], levels = rev(comp))]
g <- ggplot(l, aes(factor(anio), value, fill = componente)) + geom_col(width = 0.7) +
  scale_fill_manual(values = c("#9aa5ad", "#e0702d", "#2a78d6"), name = NULL) +
  labs(title = "Precio final de la electricidad por componentes", subtitle = "Media anual ponderada por energía, en €/MWh. 2026: enero a noviembre", x = NULL, y = NULL,
       caption = "Fuente: elaboración propia con datos de Red Eléctrica (REData).") + tema
guardar(g, "F3_precio_componentes")
a[, peso_ajuste := 100 * p_ajuste / p_final]
print(a[, .(anio, p_diario, p_ajuste, p_resto, p_final, peso_ajuste)], digits = 3)
print(d[fecha >= "2025-01-01", .(mes, p_diario, p_ajuste, cuota_renovable)], digits = 3)

# Comparación homogénea de 2026: enero-noviembre frente al mismo periodo de 2025
ytd <- d[month(fecha) <= 11, .(demanda = sum(demanda_gwh), cuota = 100 * sum(renovable_gwh) / sum(generacion_gwh), solar = sum(solar_fv),
         p_diario = weighted.mean(p_diario, energia_mwh), p_ajuste = weighted.mean(p_ajuste, energia_mwh)), by = .(anio = year(fecha))]
print(ytd[anio >= 2023], digits = 4)

# Renovables y precio del mercado diario: efectos fijos de mes y de año o trimestre, errores Newey-West
suppressPackageStartupMessages({library(sandwich); library(lmtest)})
vc <- function(m) NeweyWest(m, lag = 3, prewhite = FALSE)
modelos <- list(
  simple   = lm(log(p_diario) ~ cuota_renovable, d),
  controles = lm(log(p_diario) ~ cuota_renovable + log(demanda_gwh) + mes_n + anio, d),
  # El gas cambió mucho dentro de 2021, 2022 y 2026: se excluyen esos años o se comparan solo meses del mismo trimestre
  sin_crisis = lm(log(p_diario) ~ cuota_renovable + log(demanda_gwh) + mes_n + anio, d[!(anio %in% c("2021", "2022", "2026"))]),
  trimestre  = lm(log(p_diario) ~ cuota_renovable + log(demanda_gwh) + mes_n + trim, d)
)
tab <- rbindlist(lapply(names(modelos), function(k) {
  ct <- coeftest(modelos[[k]], vcov. = vc(modelos[[k]]))["cuota_renovable", ]
  data.table(modelo = k, coef = ct[1], ee = ct[2], p = ct[4], efecto10pp = 100 * (exp(10 * ct[1]) - 1),
             inf = 100 * (exp(10 * (ct[1] - 1.96 * ct[2])) - 1), sup = 100 * (exp(10 * (ct[1] + 1.96 * ct[2])) - 1),
             n = nobs(modelos[[k]]), r2 = summary(modelos[[k]])$r.squared)
}))
print(tab, digits = 3)
fwrite(tab, file.path(dir_datos, "regresion_precio.csv"))
