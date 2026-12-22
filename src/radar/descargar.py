"""Descarga de los ZIP de licitaciones de PLACSP (sindicación 643).

Sustituye la descarga manual de la Actividad 1 y sirve para ampliar el histórico en la
Actividad 2. Los ZIP que ya están en la carpeta no se vuelven a descargar. De cada ZIP
se anota el SHA-256 y la fecha en `descargas.csv`, para poder comprobar después que
trabajamos con los mismos ficheros. Nada de esto se sube a git (ver `.gitignore`).

Periodos: AAAAMM para un fichero mensual (202609) o AAAA para el fichero anual de un
año cerrado (2025). Conviene comprobar antes en la página oficial que el fichero existe.

Uso, desde la raíz del repositorio:
    python src/radar/descargar.py 202609 202610
"""

from __future__ import annotations

import argparse
import csv
import hashlib
import shutil
import urllib.request
import zipfile
from datetime import date
from pathlib import Path

URL_BASE = "https://contrataciondelestado.es/sindicacion/sindicacion_643/"
RAIZ = Path(__file__).resolve().parents[2]
DESTINO = RAIZ / "data" / "raw" / "placsp"
CAMPOS = ["fichero", "bytes", "sha256", "fecha_descarga"]


def nombre_zip(periodo: str) -> str:
    """Nombre del ZIP de un periodo (AAAA o AAAAMM)."""
    if not (periodo.isdigit() and len(periodo) in (4, 6)):
        raise ValueError(f"Periodo no válido: {periodo}. Usa AAAA o AAAAMM, por ejemplo 202609")
    return f"licitacionesPerfilesContratanteCompleto3_{periodo}.zip"


def sha256(ruta: Path) -> str:
    """SHA-256 del fichero, leído por bloques porque los ZIP pesan cientos de MB."""
    resumen = hashlib.sha256()
    with ruta.open("rb") as f:
        while bloque := f.read(1024 * 1024):
            resumen.update(bloque)
    return resumen.hexdigest()


def descargar(url: str, ruta: Path) -> None:
    """Descarga a un fichero .part y lo renombra al final, para que una descarga
    cortada no deje un ZIP a medias con el nombre bueno."""
    temporal = ruta.with_suffix(".part")
    try:
        with urllib.request.urlopen(url, timeout=60) as respuesta, temporal.open("wb") as f:
            shutil.copyfileobj(respuesta, f)
        # Si el fichero no existe o la petición se bloquea, PLACSP puede devolver una
        # página HTML con código 200 en vez de un error, así que comprobamos que es un ZIP
        if not zipfile.is_zipfile(temporal):
            raise ValueError("lo descargado no es un ZIP (¿periodo no publicado o petición rechazada?)")
    except Exception:
        temporal.unlink(missing_ok=True)
        raise
    temporal.replace(ruta)  # replace sobrescribe también en Windows; rename falla si existe


def leer_registro(ruta: Path) -> dict:
    if not ruta.exists():
        return {}
    with ruta.open(newline="", encoding="utf-8") as f:
        return {fila["fichero"]: fila for fila in csv.DictReader(f)}


def guardar_registro(ruta: Path, registro: dict) -> None:
    with ruta.open("w", newline="", encoding="utf-8") as f:
        escritor = csv.DictWriter(f, fieldnames=CAMPOS)
        escritor.writeheader()
        escritor.writerows(registro[nombre] for nombre in sorted(registro))


def main() -> None:
    parser = argparse.ArgumentParser(description="Descarga los ZIP de licitaciones de PLACSP.")
    parser.add_argument("periodos", nargs="+", help="AAAAMM (mensual) o AAAA (anual)")
    parser.add_argument("--destino", type=Path, default=DESTINO, help="por defecto, data/raw/placsp/")
    args = parser.parse_args()

    args.destino.mkdir(parents=True, exist_ok=True)
    ruta_registro = args.destino / "descargas.csv"
    registro = leer_registro(ruta_registro)

    for periodo in args.periodos:
        try:
            nombre = nombre_zip(periodo)
            ruta = args.destino / nombre
            if ruta.exists():
                print(f"{nombre}: ya existe, no se descarga")
                # Si llegó a mano, no sabemos la fecha de descarga
                fecha = registro.get(nombre, {}).get("fecha_descarga", "")
            else:
                print(f"{nombre}: descargando...")
                descargar(URL_BASE + nombre, ruta)
                fecha = date.today().isoformat()
        except Exception as error:
            # Si un periodo falla seguimos con los demás
            print(f"  Error en {periodo}: {error}")
            continue

        huella = sha256(ruta)
        print(f"  {ruta.stat().st_size:,} bytes, SHA-256 {huella}")
        registro[nombre] = {"fichero": nombre, "bytes": ruta.stat().st_size,
                            "sha256": huella, "fecha_descarga": fecha}
        guardar_registro(ruta_registro, registro)


if __name__ == "__main__":
    main()
