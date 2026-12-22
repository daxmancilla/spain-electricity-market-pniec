# Ejecuta todo el estudio en orden. Lanzar desde la carpeta codigo/:  Rscript ejecutar_todo.R
# Los dos primeros pasos usan Python. Si no se llama "python" en tu equipo, define la variable PYTHON.
python <- Sys.getenv("PYTHON", "python")
for (s in c("01_descargar_datos.py", "02_preparar_datos.py")) {
  cat("\n==>", s, "\n")
  if (system2(python, s) != 0) stop("Ha fallado ", s)
}
for (s in c("03_descriptivos.R", "04_validacion.R", "05_pronostico_pniec.R", "06_tablas_latex.R")) {
  cat("\n==>", s, "\n")
  source(s, local = new.env(), encoding = "UTF-8")
}
