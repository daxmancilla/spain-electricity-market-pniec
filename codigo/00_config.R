# Rutas, paquetes y opciones comunes. Los scripts se ejecutan desde la carpeta codigo/.
suppressPackageStartupMessages({
  library(data.table)
  library(forecast)
  library(ggplot2)
})
ruta_base <- normalizePath("..", winslash = "/")
dir_datos <- file.path(ruta_base, "datos_procesados")
dir_fig   <- file.path(ruta_base, "resultados", "figuras")
dir_tab   <- file.path(ruta_base, "informe", "tablas")
for (d in c(dir_fig, dir_tab)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

OBJETIVO_PNIEC <- 81          # % de generación renovable en 2030 (PNIEC 2023-2030)
H <- 12                       # horizonte de previsión en meses

cargar <- function() {
  d <- fread(file.path(dir_datos, "mensual.csv"), encoding = "UTF-8")
  d[, fecha := as.Date(paste0(mes, "-01"))][]
}
serie <- function(x) ts(x, start = c(2015, 1), frequency = 12)
num <- function(x, dec = 1) formatC(x, format = "f", digits = dec, big.mark = ".", decimal.mark = ",")

tema <- theme_minimal(base_size = 11) +
  theme(panel.grid.minor = element_blank(), legend.position = "bottom",
        plot.title = element_text(face = "bold", size = 12), plot.title.position = "plot")
guardar <- function(g, nombre, ancho = 7.2, alto = 4) {
  ggsave(file.path(dir_fig, paste0(nombre, ".png")), g, width = ancho, height = alto, dpi = 200, bg = "white")
}
