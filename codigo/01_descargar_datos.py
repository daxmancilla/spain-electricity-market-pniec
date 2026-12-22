"""Descarga los datos mensuales del sistema eléctrico español de la API pública de Red Eléctrica (REData).

Guarda un JSON por indicador y año en datos_originales/. Los ficheros que ya existen no se vuelven a pedir,
así que si la API falla basta con ejecutar el script otra vez.
"""
import json
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

BASE = "https://apidatos.ree.es/es/datos"
INDICADORES = {
    "demanda": "demanda/evolucion",
    "generacion": "generacion/estructura-generacion",
    "precio": "mercados/componentes-precio-energia-cierre-desglose",
}
PRIMER_ANIO, ULTIMO_ANIO, ULTIMO_MES = 2015, 2026, "11-30"
INTENTOS = 3
DESTINO = Path(__file__).resolve().parent.parent / "datos_originales"


def pedir(ruta, anio):
    fin = ULTIMO_MES if anio == ULTIMO_ANIO else "12-31"
    url = f"{BASE}/{ruta}?start_date={anio}-01-01T00:00&end_date={anio}-{fin}T23:59&time_trunc=month"
    peticion = urllib.request.Request(url, headers={"Accept": "application/json", "User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(peticion, timeout=25) as r:
        return json.loads(r.read().decode("utf-8"))


def descargar_indicador(nombre):
    """Descarga un indicador año a año y devuelve la lista de fallos."""
    fallos = []
    for anio in range(PRIMER_ANIO, ULTIMO_ANIO + 1):
        fichero = DESTINO / f"{nombre}_{anio}.json"
        if fichero.exists():
            continue
        for intento in range(1, INTENTOS + 1):
            try:
                datos = pedir(INDICADORES[nombre], anio)
                fichero.write_text(json.dumps(datos, ensure_ascii=False), encoding="utf-8")
                break
            except (OSError, ValueError) as error:
                if intento == INTENTOS:
                    fallos.append(f"{nombre} {anio}: {error}")
                time.sleep(2 * intento)
        print(nombre, anio, "ok" if fichero.exists() else "fallo", flush=True)
    return fallos


def main():
    DESTINO.mkdir(exist_ok=True)
    with ThreadPoolExecutor(max_workers=len(INDICADORES)) as grupo:
        fallos = [f for lista in grupo.map(descargar_indicador, INDICADORES) for f in lista]
    print("Ficheros:", len(list(DESTINO.glob("*.json"))), "Fallos:", fallos or "ninguno")
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
