"""Genera la capa silver de licitaciones TI a partir de los ZIP mensuales de PLACSP.

Es el proceso del notebook de la Actividad 1 (`notebooks/01_python.ipynb`) sin el EDA,
para cualquier número de meses y con un solo comando:

1. Extracción: cada ZIP se lee una vez con `radar.placsp` y se guarda en
   `data/raw/placsp/extraido/<AAAAMM>/`. Si se añade un mes, solo se lee ese.
2. Limpieza: pasos L1 a L8 de `radar.limpieza`.
3. Validación: si falla alguna comprobación, no se escribe la silver.
4. Guardado en `data/silver/`, con un resumen (ZIP usados, recuentos, registro de
   limpieza y comprobaciones) en `placsp_ti_resumen.json`.

Ojo: el notebook de la Actividad 1 escribe los mismos ficheros de silver con sus dos
meses. Si se vuelve a ejecutar el notebook, hay que volver a lanzar este script antes
de cargar gold. El resumen dice siempre con qué ZIP se generó la silver.

Uso, desde la raíz del repositorio:
    python src/radar/pipeline.py                  # todos los ZIP de data/raw/placsp
    python src/radar/pipeline.py 202510 202610    # solo los meses de ese rango
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

import pandas as pd

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "src"))

from radar.limpieza import limpiar, validar  # noqa: E402
from radar.placsp import leer_zip  # noqa: E402

DIR_RAW = RAIZ / "data" / "raw" / "placsp"
DIR_EXTRAIDO = DIR_RAW / "extraido"
DIR_SILVER = RAIZ / "data" / "silver"
PREFIJO = "licitacionesPerfilesContratanteCompleto3_"
TABLAS = ("versiones", "resultados", "borrados")


def periodo(ruta_zip: Path) -> str:
    """AAAAMM (o AAAA en un fichero anual) a partir del nombre del ZIP."""
    return ruta_zip.stem.removeprefix(PREFIJO)


def zips_disponibles(desde: str | None = None, hasta: str | None = None) -> list[Path]:
    """ZIP mensuales de data/raw/placsp, en orden, opcionalmente entre dos meses AAAAMM."""
    rutas = sorted(DIR_RAW.glob(f"{PREFIJO}*.zip"))
    if desde:
        rutas = [r for r in rutas if periodo(r) >= desde]
    if hasta:
        rutas = [r for r in rutas if periodo(r) <= hasta]
    return rutas


def extraer(ruta_zip: Path, regenerar: bool = False) -> dict:
    """Tablas de texto de un ZIP, usando la copia en parquet si ya existe."""
    carpeta = DIR_EXTRAIDO / periodo(ruta_zip)
    rutas = {t: carpeta / f"{t}.parquet" for t in TABLAS}
    ruta_meta = carpeta / "meta.json"
    if regenerar or not ruta_meta.exists():
        inicio = time.time()
        datos = leer_zip(ruta_zip, solo_ti=True)
        carpeta.mkdir(parents=True, exist_ok=True)
        for tabla in TABLAS:
            datos[tabla].to_parquet(rutas[tabla], index=False)
        # meta.json se escribe al final: si existe, la extracción del mes está completa
        ruta_meta.write_text(json.dumps(datos["meta"], ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"  {ruta_zip.name}: leído en {time.time() - inicio:.0f} s")
    datos = {t: pd.read_parquet(rutas[t]).astype("string") for t in TABLAS}
    datos["meta"] = json.loads(ruta_meta.read_text(encoding="utf-8"))
    return datos


def extraer_varios(rutas_zip: list[Path], regenerar: bool = False) -> dict:
    """Concatena lo extraído de varios ZIP y añade la columna `archivo` (como `leer_varios`)."""
    partes = {t: [] for t in TABLAS}
    metas = []
    for ruta in rutas_zip:
        datos = extraer(ruta, regenerar)
        for tabla in TABLAS:
            partes[tabla].append(datos[tabla].assign(archivo=ruta.name).astype({"archivo": "string"}))
        metas.append(datos["meta"])
    return {t: pd.concat(partes[t], ignore_index=True) for t in TABLAS} | {"meta": metas}


def main() -> None:
    parser = argparse.ArgumentParser(description="Genera la silver de PLACSP TI a partir de los ZIP mensuales.")
    parser.add_argument("desde", nargs="?", help="Primer mes (AAAAMM). Por defecto, el primer ZIP disponible.")
    parser.add_argument("hasta", nargs="?", help="Último mes (AAAAMM). Por defecto, el último ZIP disponible.")
    parser.add_argument("--regenerar", action="store_true", help="Vuelve a leer los ZIP aunque exista la extracción.")
    args = parser.parse_args()

    rutas = zips_disponibles(args.desde, args.hasta)
    if not rutas:
        sys.exit(f"No hay ZIP en {DIR_RAW} para ese rango. Ver data/README.md")
    print(f"1. Extracción de {len(rutas)} ZIP ({periodo(rutas[0])} a {periodo(rutas[-1])})")
    raw = extraer_varios(rutas, args.regenerar)

    print("2. Limpieza (L1 a L8)")
    versiones, resultados, registro = limpiar(raw)
    print(registro[registro["afectadas"] > 0].to_string(index=False))

    print("3. Validación")
    comprobaciones = validar(versiones, resultados)
    print(comprobaciones.to_string(index=False))
    if not comprobaciones["ok"].all():
        sys.exit("Alguna comprobación ha fallado: no se escribe la silver.")

    print("4. Guardado")
    DIR_SILVER.mkdir(parents=True, exist_ok=True)
    versiones.to_parquet(DIR_SILVER / "placsp_ti_versiones.parquet", index=False)
    resultados.to_parquet(DIR_SILVER / "placsp_ti_resultados.parquet", index=False)
    resumen = {
        "zips": [r.name for r in rutas],
        "versiones": int(len(versiones)),
        "expedientes": int(versiones["atom_id"].nunique()),
        "resultados": int(len(resultados)),
        "lotes": int(resultados[["atom_id", "lote_id"]].drop_duplicates().shape[0]),
        "updated_min": str(versiones["updated"].min()),
        "updated_max": str(versiones["updated"].max()),
        "extraccion": raw["meta"],
        "registro_limpieza": registro.to_dict(orient="records"),
        "comprobaciones": comprobaciones.to_dict(orient="records"),
    }
    (DIR_SILVER / "placsp_ti_resumen.json").write_text(json.dumps(resumen, ensure_ascii=False, indent=2),
                                                       encoding="utf-8")
    print(f"Silver en {DIR_SILVER}: {resumen['versiones']:,} versiones de {resumen['expedientes']:,} "
          f"expedientes y {resumen['resultados']:,} resultados ({resumen['lotes']:,} lotes)")


if __name__ == "__main__":
    main()
