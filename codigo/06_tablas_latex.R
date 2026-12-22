# Cifras y tablas del informe. Todos los números del texto salen de aquí.
source("00_config.R")
d <- cargar()
a <- fread(file.path(dir_datos, "anual.csv")); val <- fread(file.path(dir_datos, "validacion_resumen.csv"))
prev <- fread(file.path(dir_datos, "prevision.csv")); reg <- fread(file.path(dir_datos, "regresion_precio.csv"))
rit <- fread(file.path(dir_datos, "ritmos_pniec.csv")); v <- fread(file.path(dir_datos, "validacion.csv"))
d[, `:=`(anio = year(fecha), cuota12 = 100 * frollsum(renovable_gwh, 12) / frollsum(generacion_gwh, 12))]
cifras <- list(); pon <- function(n, x, dec = 1) cifras[[n]] <<- if (is.character(x)) x else num(x, dec)
aa <- function(y, c) a[anio == y][[c]]; ytd <- function(y, c) d[anio == y & month(fecha) <= 11, sum(get(c))] / 1000
nombre_mes <- c("enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre")

pon("cuotaQuince", aa(2015, "cuota_renovable")); pon("cuotaVeinticuatro", aa(2024, "cuota_renovable")); pon("cuotaVeinticinco", aa(2025, "cuota_renovable"))
pon("cuotaHoy", tail(d$cuota12, 1)); im <- which.max(d$cuota12); pon("cuotaMax", d$cuota12[im]); pon("cuotaMaxMes", paste(nombre_mes[month(d$fecha[im])], "de", d$anio[im]))
pon("demVeinticinco", aa(2025, "demanda_gwh") / 1000); pon("varDemVeinticinco", aa(2025, "var_demanda")); pon("demOficialDif", 100 * (aa(2025, "demanda_gwh") / 256086 - 1))
pon("demYtd", ytd(2026, "demanda_gwh")); pon("varDemYtd", 100 * (ytd(2026, "demanda_gwh") / ytd(2025, "demanda_gwh") - 1))
dif <- function(c) abs(ytd(2026, c) - ytd(2024, c))
pon("difGen", dif("generacion_gwh")); pon("difSolar", dif("solar_fv")); pon("difEolica", dif("eolica")); pon("difHidro", dif("hidraulica")); pon("difCiclo", dif("ciclo_combinado")); pon("difRenov", dif("renovable_gwh"))
for (y in c(2019, 2022, 2024, 2025, 2026)) { s <- c("2019" = "Diecinueve", "2022" = "Veintidos", "2024" = "Veinticuatro", "2025" = "Veinticinco", "2026" = "Veintiseis")[as.character(y)]
  pon(paste0("ajuste", s), aa(y, "p_ajuste")); pon(paste0("diario", s), aa(y, "p_diario")); pon(paste0("pesoAjuste", s), 100 * aa(y, "p_ajuste") / aa(y, "p_final"), 0) }
pon("diarioFeb", d[mes == "2026-02", p_diario]); pon("diarioNov", d[mes == "2026-11", p_diario])
coste <- d[anio == 2026, sum(p_ajuste * energia_mwh)] / 1e6; pon("costeAjuste", coste, 0)
ef <- function(m, c) abs(reg[modelo == m][[c]])
for (m in c("controles", "sin_crisis", "trimestre")) { s <- c(controles = "Base", sin_crisis = "Sin", trimestre = "Trim")[m]
  pon(paste0("ef", s), ef(m, "efecto10pp"), 0); pon(paste0("ef", s, "Min"), ef(m, "sup"), 0); pon(paste0("ef", s, "Max"), ef(m, "inf"), 0) }
nec <- rit[caso %like% "Necesario"]; pon("ritmoNec", nec$ritmo)
pon("ritmoCinco", rit[caso %like% "2019 a nov. 2024", ritmo]); pon("ritmoSiete", rit[caso %like% "2019 a nov. 2026", ritmo]); pon("ritmoDos", rit[caso %like% "nov. 2024 a nov. 2026", ritmo])
pon("finCinco", rit[caso %like% "2019 a nov. 2024", cuota_2030], 0); pon("finSiete", rit[caso %like% "2019 a nov. 2026", cuota_2030], 0); pon("finDos", rit[caso %like% "nov. 2024 a nov. 2026", cuota_2030], 0)
demp <- prev[serie == "demanda", sum(prev)] / 1000; demo <- sum(tail(d$demanda_gwh, 12)) / 1000
pon("demPrev", demp); pon("demDoce", demo); pon("varDemPrev", 100 * (demp / demo - 1))
gen12 <- d[(.N - 11):.N, generacion_gwh]; pon("cuotaPrev", weighted.mean(prev[serie == "cuota", prev], gen12))
pp <- prev[serie == "precio"]; pon("precioPrevMin", min(pp$prev), 0); pon("precioPrevMax", max(pp$prev), 0); pon("precioInf", pp$inf[H], 0); pon("precioSup", pp$sup[H], 0)
nom <- c(ingenuo = "ingenuo", ets = "ETS", arima = "ARIMA", combinada = "Media de ETS y ARIMA")
for (s in c("demanda", "precio", "cuota")) { x <- val[serie == s & modelo != "ingenuo"][which.min(rmse)]; S <- c(demanda = "Dem", precio = "Pre", cuota = "Cuo")[s]
  pon(paste0("mejor", S), unname(nom[x$modelo])); pon(paste0("mape", S), x$mape); pon(paste0("mapeIng", S), val[serie == s & modelo == "ingenuo", mape]) }
pon("nOrigenes", as.character(uniqueN(v$origen)))
writeLines(sprintf("\\newcommand{\\%s}{%s}", names(cifras), unlist(cifras)), file.path(dir_tab, "cifras.tex"), useBytes = TRUE)

tabla <- function(f, alin, cab, filas) writeLines(enc2utf8(c(sprintf("\\begin{tabular}{%s}", alin), "\\toprule", paste(cab, "\\\\"), "\\midrule", paste(filas, "\\\\"), "\\bottomrule", "\\end{tabular}")), file.path(dir_tab, f), useBytes = TRUE)
f1 <- a[, paste(ifelse(meses < 12, paste0(anio, "*"), anio), num(demanda_gwh / 1000), num(cuota_renovable), num(eolica / 1000), num(solar_fv / 1000), num(hidraulica / 1000), num(ciclo_combinado / 1000), num(p_diario), num(p_ajuste), num(p_final), sep = " & ")]
tabla("T1_anual.tex", "lrrrrrrrrr", "Año & Demanda & Renovable & Eólica & Solar & Hidráulica & Ciclo & Diario & Ajuste & Final", f1)
ord <- c("ingenuo", "ets", "arima", "combinada"); nomt <- c(ingenuo = "Mismo mes del año anterior", ets = "ETS", arima = "ARIMA", combinada = "Media de ETS y ARIMA")
w <- dcast(val, modelo ~ serie, value.var = "mape")[match(ord, modelo)]
v1 <- dcast(v[h == 1, .(m = 100 * mean(abs(error / real))), by = .(serie, modelo)], modelo ~ serie, value.var = "m")[match(ord, modelo)]
tabla("T2_validacion.tex", "lrrrrrr", "Modelo & Demanda & Cuota & Precio & Demanda & Cuota & Precio", paste(nomt[ord], num(v1$demanda), num(v1$cuota), num(v1$precio), num(w$demanda), num(w$cuota), num(w$precio), sep = " & "))
nm <- c(simple = "Sin controles", controles = "Demanda, mes y año", sin_crisis = "Igual, sin 2021, 2022 y 2026", trimestre = "Demanda, mes y trimestre de cada año")
sg <- function(x) sub("-", "$-$", num(x)); tabla("T3_precio.tex", "lrrr", "Controles & Cambio en el precio (\\%) & Intervalo del 95 \\% & Meses", reg[, paste(nm[modelo], sg(efecto10pp), paste0("[", sg(inf), "; ", sg(sup), "]"), n, sep = " & ")])
cat(readLines(file.path(dir_tab, "cifras.tex"), encoding = "UTF-8"), sep = "\n")
