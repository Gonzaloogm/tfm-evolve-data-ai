"""Crea la base de PostgreSQL del proyecto y carga la silver.

Pasos, en este orden:
1. `sql/01_crear_tablas.sql`: borra y crea los esquemas `silver` y `gold` con sus tablas.
2. Catálogos de `gold` (estado, procedimiento, tipo de contrato y resultado) desde
   `src/radar/codigos.py`, para que las etiquetas estén en un único sitio.
3. Copia de los parquet de `data/silver/` en `silver.versiones` y `silver.resultados`.
4. Los scripts de gold que ya existan (`sql/02_generar_gold.sql`, `sql/03_vistas.sql`...).

Como el paso 1 borra todo, ejecutar el script varias veces no duplica filas.

La conexión se lee de `.env` (ver `.env.example`); nunca hay contraseñas en el código.

Uso, desde la raíz del repositorio y con la base levantada (`docker compose up -d`):
    python src/radar/base_datos.py
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

import pandas as pd
import psycopg

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "src"))

from radar import codigos  # noqa: E402

DIR_SQL = RAIZ / "sql"
DIR_SILVER = RAIZ / "data" / "silver"
TABLAS_SILVER = {
    "silver.versiones": DIR_SILVER / "placsp_ti_versiones.parquet",
    "silver.resultados": DIR_SILVER / "placsp_ti_resultados.parquet",
}
# Scripts que se ejecutan después de cargar la silver, si existen
SCRIPTS_GOLD = ["02_generar_gold.sql", "03_vistas.sql"]


def leer_env(ruta: Path = RAIZ / ".env") -> dict:
    """Variables de conexión: las del entorno y, si no están, las de .env."""
    valores = {}
    if ruta.exists():
        for linea in ruta.read_text(encoding="utf-8").splitlines():
            linea = linea.strip()
            if linea and not linea.startswith("#") and "=" in linea:
                clave, valor = linea.split("=", 1)
                valores[clave.strip()] = valor.strip()
    claves = ["POSTGRES_HOST", "POSTGRES_PORT", "POSTGRES_DB", "POSTGRES_USER", "POSTGRES_PASSWORD"]
    config = {c: os.environ.get(c, valores.get(c)) for c in claves}
    faltan = [c for c, v in config.items() if not v]
    if faltan:
        sys.exit(f"Faltan variables de conexión: {faltan}. Copia .env.example como .env")
    return config


def conectar() -> psycopg.Connection:
    c = leer_env()
    return psycopg.connect(host=c["POSTGRES_HOST"], port=c["POSTGRES_PORT"], dbname=c["POSTGRES_DB"],
                           user=c["POSTGRES_USER"], password=c["POSTGRES_PASSWORD"])


def ejecutar_sql(conexion: psycopg.Connection, ruta: Path) -> None:
    with conexion.cursor() as cur:
        cur.execute(ruta.read_text(encoding="utf-8"))


def cargar_catalogos(conexion: psycopg.Connection) -> dict:
    """Rellena los catálogos de gold a partir de codigos.py y devuelve cuántas filas tiene cada uno."""
    def categoria(codigo: str) -> str:
        if codigo in codigos.RESULTADOS_DESIERTO:
            return "desierto"
        return "adjudicado" if codigo in codigos.RESULTADOS_ADJUDICADO else "otro"

    filas = {
        "gold.cat_estado": [(c, d) for c, d in codigos.ESTADO.items()],
        "gold.cat_procedimiento": [(c, d, c in codigos.PROCEDIMIENTOS_NEGOCIADOS)
                                   for c, d in codigos.PROCEDIMIENTO.items()],
        "gold.cat_tipo_contrato": [(c, d) for c, d in codigos.TIPO_CONTRATO.items()],
        "gold.cat_resultado": [(c, d, categoria(c)) for c, d in codigos.RESULTADO.items()],
    }
    with conexion.cursor() as cur:
        for tabla, valores in filas.items():
            marcas = ", ".join(["%s"] * len(valores[0]))
            cur.executemany(f"INSERT INTO {tabla} VALUES ({marcas})", valores)
    return {tabla: len(valores) for tabla, valores in filas.items()}


def _a_python(valor):
    """Convierte los valores de pandas a tipos que entiende psycopg (los nulos, a None)."""
    if valor is None or valor is pd.NA or valor is pd.NaT:
        return None
    if isinstance(valor, float) and pd.isna(valor):
        return None
    if isinstance(valor, pd.Timestamp):
        return valor.to_pydatetime()
    if hasattr(valor, "item"):  # escalares de numpy
        return valor.item()
    return valor


def cargar_tabla(conexion: psycopg.Connection, tabla: str, datos: pd.DataFrame) -> int:
    """Copia un DataFrame en una tabla con COPY, columna a columna por nombre."""
    columnas = list(datos.columns)
    if "fecha_adjudicacion" in datos:
        # En silver es fecha y hora a medianoche; en la base, DATE
        datos = datos.assign(fecha_adjudicacion=datos["fecha_adjudicacion"].dt.date)
    with conexion.cursor() as cur:
        with cur.copy(f"COPY {tabla} ({', '.join(columnas)}) FROM STDIN") as copia:
            for fila in datos.itertuples(index=False, name=None):
                copia.write_row([_a_python(v) for v in fila])
        cur.execute(f"SELECT count(*) FROM {tabla}")
        return cur.fetchone()[0]


def main() -> None:
    resumen = json.loads((DIR_SILVER / "placsp_ti_resumen.json").read_text(encoding="utf-8"))
    zips = resumen["zips"]
    print(f"Silver generada con {len(zips)} ZIP ({zips[0][-10:-4]} a {zips[-1][-10:-4]})")
    if len(zips) < 13:
        print("  Aviso: no es la silver de 13 meses. Ejecuta antes: python src/radar/pipeline.py 202510 202610")

    with conectar() as conexion:
        print("1. Esquemas y tablas (sql/01_crear_tablas.sql)")
        ejecutar_sql(conexion, DIR_SQL / "01_crear_tablas.sql")

        print("2. Catálogos")
        for tabla, n in cargar_catalogos(conexion).items():
            print(f"   {tabla:<24} {n:>7,} filas")

        print("3. Silver")
        for tabla, ruta in TABLAS_SILVER.items():
            datos = pd.read_parquet(ruta)
            n = cargar_tabla(conexion, tabla, datos)
            estado = "OK" if n == len(datos) else "NO CUADRA"
            print(f"   {tabla:<24} {n:>7,} filas (parquet: {len(datos):,}) {estado}")
            if n != len(datos):
                sys.exit("La carga no cuadra con el parquet: se deshace todo.")

        for script in SCRIPTS_GOLD:
            ruta = DIR_SQL / script
            if ruta.exists():
                print(f"4. {script}")
                ejecutar_sql(conexion, ruta)
    # Al salir del bloque `with` sin errores se confirma todo junto; si algo falla, no queda nada a medias
    print("Base creada y cargada.")


if __name__ == "__main__":
    main()
