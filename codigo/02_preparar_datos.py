"""Une los JSON de Red Eléctrica en una tabla mensual y comprueba que cuadra.

Salidas en datos_procesados/: mensual.csv (una fila por mes) y anual.csv (años completos).
"""
import json
import sys
from pathlib import Path

import pandas as pd

sys.stdout.reconfigure(encoding="utf-8")
RAIZ = Path(__file__).resolve().parent.parent
ORIGEN, DESTINO = RAIZ / "datos_originales", RAIZ / "datos_procesados"

GRUPOS = {
    "Eólica": "eolica", "Solar fotovoltaica": "solar_fv", "Hidráulica": "hidraulica",
    "Nuclear": "nuclear", "Ciclo combinado": "ciclo_combinado", "Carbón": "carbon",
    "Cogeneración": "cogeneracion",
}
PRECIOS = {
    "Mercado diario": "p_diario", "Servicios de ajuste": "p_ajuste", "Pagos por capacidad": "p_capacidad",
    "Mecanismo ajuste RD-L 10/2022": "p_mecanismo", "Precio total (€/MWh)": "p_final",
}


def leer(nombre):
    """Devuelve una fila por serie y mes. Las series se unen por fecha, no por posición: algunas tienen huecos."""
    filas = []
    for fichero in sorted(ORIGEN.glob(f"{nombre}_*.json")):
        for bloque in json.loads(fichero.read_text(encoding="utf-8"))["included"]:
            series = bloque["attributes"].get("content") or [bloque]
            for serie in series:
                for v in serie["attributes"]["values"]:
                    filas.append((v["datetime"][:7], serie["type"], serie["attributes"].get("type"), v["value"]))
    t = pd.DataFrame(filas, columns=["mes", "serie", "clase", "valor"])
    assert not t.duplicated(["mes", "serie"]).any(), f"series repetidas en {nombre}"
    return t


demanda = leer("demanda").set_index("mes")["valor"].div(1000).rename("demanda_gwh")
gen = leer("generacion")
print("Tecnologías:", ", ".join(f"{s} ({c})" for s, c in gen[["serie", "clase"]].drop_duplicates().values))
total = gen[gen.serie == "Generación total"].set_index("mes")["valor"]
tecnologias = gen[gen.serie != "Generación total"].copy()
renovable = tecnologias[tecnologias.clase == "Renovable"].groupby("mes")["valor"].sum()
grupos = (tecnologias.assign(grupo=tecnologias.serie.map(GRUPOS).fillna("resto"))
          .pivot_table(index="mes", columns="grupo", values="valor", aggfunc="sum").fillna(0))
precio = leer("precio")
precio = precio[precio.serie.isin(PRECIOS)].assign(serie=lambda d: d.serie.map(PRECIOS)).pivot(index="mes", columns="serie", values="valor")
precio["p_mecanismo"] = precio["p_mecanismo"].fillna(0)
energia = leer("precio").query("serie == 'Energía de cierre (MWh)'").set_index("mes")["valor"].rename("energia_mwh")

mensual = pd.concat([demanda, total.div(1000).rename("generacion_gwh"), renovable.div(1000).rename("renovable_gwh"),
                     grupos.div(1000), precio, energia], axis=1).sort_index()
mensual.index.name = "mes"
mensual["cuota_renovable"] = 100 * mensual.renovable_gwh / mensual.generacion_gwh

# Comprobaciones
esperados = pd.period_range("2015-01", "2026-11", freq="M").astype(str)
assert list(mensual.index) == list(esperados), "faltan o sobran meses"
assert not mensual.isna().any().any(), mensual.isna().sum()[lambda s: s > 0]
descuadre = (grupos.sum(axis=1) / total - 1).abs().max()
print(f"Suma de tecnologías frente al total publicado: diferencia máxima {100 * descuadre:.3f} %")

m = mensual.assign(anio=[x[:4] for x in mensual.index])
ponderado = lambda c: m[c].mul(m.energia_mwh).groupby(m.anio).sum() / m.groupby("anio").energia_mwh.sum()
anual = m.groupby("anio")[["demanda_gwh", "generacion_gwh", "renovable_gwh", *GRUPOS.values(), "resto"]].sum()
anual["cuota_renovable"] = 100 * anual.renovable_gwh / anual.generacion_gwh
for c in PRECIOS.values():
    anual[c] = ponderado(c)
anual["var_demanda"] = 100 * anual.demanda_gwh.pct_change()
anual["meses"] = m.groupby("anio").size()

DESTINO.mkdir(exist_ok=True)
mensual.round(4).to_csv(DESTINO / "mensual.csv", encoding="utf-8")
anual.round(4).to_csv(DESTINO / "anual.csv", encoding="utf-8")
print(anual[["meses", "demanda_gwh", "var_demanda", "cuota_renovable", "eolica", "solar_fv", "p_diario", "p_ajuste", "p_final"]].round(1).to_string())
