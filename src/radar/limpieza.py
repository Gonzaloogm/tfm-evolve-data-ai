"""Limpieza de lo extraído de PLACSP hasta la capa silver.

Son las mismas reglas que se justificaron en `notebooks/01_python.ipynb` (pasos L1 a L6),
pasadas a funciones para poder aplicarlas a cualquier número de meses sin el notebook.
Las reglas no cambian: si se cambia una, hay que cambiarla también en el notebook y
anotarlo en `docs/decisiones.md`.

Para la Actividad 2 se añaden dos pasos que no estaban en la Actividad 1:
- L7 · Clave del órgano (`organo_clave`), a partir de ID_PLATAFORMA.
- L8 · Identificador de lote (`lote_id`), para que gold tenga una fila por lote.

Cada paso anota en `registro` cuántas filas afecta, igual que en el notebook.
"""

from __future__ import annotations

import numpy as np
import pandas as pd

from radar import codigos

CLAVE_VERSION = ["atom_id", "updated"]
CLAVE_RESULTADO = ["atom_id", "updated", "orden_resultado"]


def _anotar(registro: list, paso, tabla, antes, despues, afectadas, motivo) -> None:
    registro.append({"paso": paso, "tabla": tabla, "filas_antes": antes, "filas_despues": despues,
                     "afectadas": int(afectadas), "motivo": motivo})


def l1_duplicados(v: pd.DataFrame, r: pd.DataFrame, registro: list) -> tuple[pd.DataFrame, pd.DataFrame]:
    """L1 · Versión repetida (atom_id + updated): se conserva la del documento más reciente.

    Los nombres de documento llevan fecha y hora (..._AAAAMMDD_HHMMSS_n.atom) y los de
    archivo el mes, así que ordenar por archivo y documento deja al final la más reciente.
    """
    columnas_contenido = [c for c in v.columns if c not in ("documento", "archivo")]
    conflictos = v.drop_duplicates(columnas_contenido).duplicated(CLAVE_VERSION).sum()

    antes = len(v)
    v = v.sort_values(["archivo", "documento"]).drop_duplicates(CLAVE_VERSION, keep="last")
    _anotar(registro, "L1", "versiones", antes, len(v), antes - len(v),
            f"Versión repetida (atom_id+updated): se conserva el documento más reciente "
            f"({conflictos} con estado u otros campos actualizados)")
    antes = len(r)
    origen = v[CLAVE_VERSION + ["archivo", "documento"]]
    r = r.merge(origen, on=CLAVE_VERSION + ["archivo", "documento"], how="inner")
    _anotar(registro, "L1", "resultados", antes, len(r), antes - len(r), "Resultados de copias descartadas de la versión")
    return v, r


def l2_tipos(v: pd.DataFrame, r: pd.DataFrame, registro: list) -> tuple[pd.DataFrame, pd.DataFrame]:
    """L2 · Fechas a datetime, importes y duración a decimal, recuentos a entero."""
    v = v.copy()
    r = r.copy()
    v["updated"] = pd.to_datetime(v["updated"], utc=True, errors="coerce")
    v["fin_presentacion"] = pd.to_datetime(v["fin_presentacion_fecha"].fillna("") + " " +
                                           v["fin_presentacion_hora"].fillna("00:00:00"), errors="coerce")
    v.loc[v["fin_presentacion_fecha"].isna(), "fin_presentacion"] = pd.NaT
    for col in ["importe_sin_iva", "importe_con_iva", "valor_estimado", "duracion"]:
        texto = v[col]
        v[col] = pd.to_numeric(texto, errors="coerce")
        _anotar(registro, "L2", "versiones", len(v), len(v), (texto.notna() & v[col].isna()).sum(),
                f"{col}: texto no numérico -> nulo")
    v["n_lotes"] = pd.to_numeric(v["n_lotes"], errors="coerce").astype("Int64")

    r["updated"] = pd.to_datetime(r["updated"], utc=True, errors="coerce")
    r["fecha_adjudicacion"] = pd.to_datetime(r["fecha_adjudicacion"], errors="coerce")
    texto = r["ofertas"]
    r["ofertas"] = pd.to_numeric(texto, errors="coerce").astype("Int64")
    _anotar(registro, "L2", "resultados", len(r), len(r), (texto.notna() & r["ofertas"].isna()).sum(),
            "ofertas: texto no numérico -> nulo")
    r["importe_adjudicacion_sin_iva"] = pd.to_numeric(r["importe_adjudicacion_sin_iva"], errors="coerce")
    r["orden_resultado"] = pd.to_numeric(r["orden_resultado"], errors="coerce").astype("Int64")
    return v, r


def l3_imposibles(v: pd.DataFrame, r: pd.DataFrame, registro: list) -> tuple[pd.DataFrame, pd.DataFrame]:
    """L3 · Importe <= 0 y ofertas negativas a nulo; importes por encima del p99,9 solo se marcan."""
    v = v.copy()
    r = r.copy()
    imposible = v["importe_sin_iva"] <= 0
    v["importe_invalido"] = imposible.fillna(False)
    v.loc[imposible.fillna(False), "importe_sin_iva"] = np.nan
    _anotar(registro, "L3", "versiones", len(v), len(v), imposible.sum(), "importe_sin_iva <= 0 -> nulo y marcado")

    umbral_atipico = v["importe_sin_iva"].quantile(0.999)
    v["importe_atipico"] = (v["importe_sin_iva"] > umbral_atipico).fillna(False)
    _anotar(registro, "L3", "versiones", len(v), len(v), v["importe_atipico"].sum(),
            f"importe > p99,9 ({umbral_atipico:,.0f} €): solo se marca")

    negativas = r["ofertas"] < 0
    r.loc[negativas.fillna(False), "ofertas"] = pd.NA
    _anotar(registro, "L3", "resultados", len(r), len(r), negativas.sum(), "ofertas < 0 -> nulo")
    r["adjudicado_sin_ofertas"] = (r["resultado"].isin(codigos.RESULTADOS_ADJUDICADO) & (r["ofertas"] == 0)).fillna(False)
    _anotar(registro, "L3", "resultados", len(r), len(r), r["adjudicado_sin_ofertas"].sum(),
            "adjudicado con 0 ofertas: inconsistente, se marca")
    return v, r


def l4_codigos(v: pd.DataFrame, r: pd.DataFrame, registro: list) -> tuple[pd.DataFrame, pd.DataFrame]:
    """L4 · Etiquetas junto a cada código, CPV principal a 8 dígitos y marcas de TI."""
    v = v.copy()
    r = r.copy()
    v["estado_desc"] = v["estado"].map(lambda c: codigos.etiqueta(codigos.ESTADO, c))
    v["procedimiento_desc"] = v["procedimiento"].map(lambda c: codigos.etiqueta(codigos.PROCEDIMIENTO, c))
    v["tipo_contrato_desc"] = v["tipo_contrato"].map(lambda c: codigos.etiqueta(codigos.TIPO_CONTRATO, c))
    r["resultado_desc"] = r["resultado"].map(lambda c: codigos.etiqueta(codigos.RESULTADO, c))
    for col in ["estado_desc", "procedimiento_desc", "tipo_contrato_desc"]:
        _anotar(registro, "L4", "versiones", len(v), len(v), (v[col] == "desconocido").sum(),
                f"{col}: código fuera de la lista")
    _anotar(registro, "L4", "resultados", len(r), len(r), (r["resultado_desc"] == "desconocido").sum(),
            "resultado_desc: código fuera de la lista")

    v["cpv_principal"] = v["cpv_principal"].str.extract(r"(\d{8})", expand=False)
    v["cpv_division"] = v["cpv_principal"].str[:2]
    lista_cpv = v["cpvs"].fillna("").str.split("|")
    v["cpv_72"] = lista_cpv.map(lambda xs: any(x.startswith("72") for x in xs))
    v["cpv_48"] = lista_cpv.map(lambda xs: any(x.startswith("48") for x in xs))
    v["procedimiento_negociado"] = v["procedimiento"].isin(codigos.PROCEDIMIENTOS_NEGOCIADOS)
    return v, r


def l5_orden(v: pd.DataFrame, borrados: pd.DataFrame) -> pd.DataFrame:
    """L5 · Numera las versiones de cada expediente y marca la primera, la última y la
    primera en plazo (PUB), que es la única que puede usar el modelo."""
    v = v.sort_values(["atom_id", "updated"]).reset_index(drop=True)
    v["n_version"] = v.groupby("atom_id").cumcount() + 1
    v["versiones_en_muestra"] = v.groupby("atom_id")["atom_id"].transform("size")
    v["es_primera_version"] = v["n_version"] == 1
    v["es_ultima_version"] = v["n_version"] == v["versiones_en_muestra"]
    primera_pub = v[v["estado"] == "PUB"].groupby("atom_id")["updated"].transform("min")
    v["es_primera_en_plazo"] = (v["estado"] == "PUB") & (v["updated"] == primera_pub.reindex(v.index))
    v["tiene_borrado"] = v["atom_id"].isin(set(borrados["atom_id"]))
    return v


def l6_columnas(v: pd.DataFrame, r: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame]:
    """L6 · Quita las columnas técnicas. No hay datos personales: el parser no extrae adjudicatarios."""
    return (v.drop(columns=["documento", "fin_presentacion_fecha", "fin_presentacion_hora"]),
            r.drop(columns=["documento"]))


def l7_clave_organo(v: pd.DataFrame, registro: list) -> pd.DataFrame:
    """L7 · Clave del órgano para gold: ID_PLATAFORMA (un perfil del contratante por órgano).

    `organo_id` toma el NIF cuando falta el DIR3 y un NIF puede agrupar varios órganos
    (ver docs/decisiones.md, 08/12). Cuando una versión no trae ID_PLATAFORMA, se busca
    su nombre exacto entre las versiones que sí lo traen: si ese nombre corresponde a un
    único ID_PLATAFORMA, se usa; si no, la clave queda nula y gold la deja fuera con un control.
    """
    v = v.copy()
    con_id = v.dropna(subset=["organo_plataforma", "organo_nombre"])
    ids_por_nombre = con_id.groupby("organo_nombre")["organo_plataforma"].unique()
    nombre_unico = ids_por_nombre[ids_por_nombre.map(len) == 1].map(lambda ids: ids[0])

    v["organo_clave"] = v["organo_plataforma"]
    v["organo_clave_origen"] = pd.Series(pd.NA, index=v.index, dtype="string")
    v.loc[v["organo_plataforma"].notna(), "organo_clave_origen"] = "ID_PLATAFORMA"
    sin_id = v["organo_plataforma"].isna()
    por_nombre = v.loc[sin_id, "organo_nombre"].map(nombre_unico)
    v.loc[sin_id, "organo_clave"] = por_nombre
    v.loc[sin_id & por_nombre.reindex(v.index).notna(), "organo_clave_origen"] = "nombre"

    _anotar(registro, "L7", "versiones", len(v), len(v), sin_id.sum(), "Sin ID_PLATAFORMA")
    _anotar(registro, "L7", "versiones", len(v), len(v), (v["organo_clave_origen"] == "nombre").sum(),
            "Sin ID_PLATAFORMA: clave recuperada por el nombre exacto del órgano")
    _anotar(registro, "L7", "versiones", len(v), len(v), v["organo_clave"].isna().sum(),
            "Sin clave de órgano (gold las excluye)")
    return v


def l8_lote(r: pd.DataFrame, registro: list) -> pd.DataFrame:
    """L8 · Identificador de lote. Si el expediente no está dividido en lotes, el XML no
    trae número de lote y se usa '0'. En un acuerdo marco con varios adjudicatarios hay
    varias filas de resultado con el mismo lote: gold las agrupa en una fila por lote."""
    r = r.copy()
    sin_lote = r["lote"].isna()
    r["lote_id"] = r["lote"].fillna("0")
    _anotar(registro, "L8", "resultados", len(r), len(r), sin_lote.sum(), "Expediente sin lotes: lote_id = '0'")
    filas_por_lote = r.groupby(["atom_id", "updated", "lote_id"])["lote_id"].transform("size")
    _anotar(registro, "L8", "resultados", len(r), len(r), (filas_por_lote > 1).sum(),
            "Filas de un lote con varios resultados (acuerdos marco con varios adjudicatarios)")
    return r


def limpiar(raw: dict) -> tuple[pd.DataFrame, pd.DataFrame, pd.DataFrame]:
    """Aplica L1 a L8 a lo extraído (`versiones`, `resultados`, `borrados`).

    Devuelve las dos tablas silver y el registro de limpieza.
    """
    registro: list = []
    v = raw["versiones"].copy()
    r = raw["resultados"].copy()
    v, r = l1_duplicados(v, r, registro)
    v, r = l2_tipos(v, r, registro)
    v, r = l3_imposibles(v, r, registro)
    v, r = l4_codigos(v, r, registro)
    v = l5_orden(v, raw["borrados"])
    v, r = l6_columnas(v, r)
    v = l7_clave_organo(v, registro)
    r = l8_lote(r, registro)
    return v, r, pd.DataFrame(registro)


def validar(v: pd.DataFrame, r: pd.DataFrame) -> pd.DataFrame:
    """Comprobaciones de la silver (las del notebook más las de L7 y L8)."""
    comprobaciones = []

    def comprobar(nombre, condicion, detalle=""):
        comprobaciones.append({"comprobacion": nombre, "ok": bool(condicion), "detalle": detalle})

    comprobar("Clave única en versiones (atom_id, updated)", not v.duplicated(CLAVE_VERSION).any())
    comprobar("Clave única en resultados (atom_id, updated, orden)", not r.duplicated(CLAVE_RESULTADO).any())
    huerfanos = ~r.set_index(CLAVE_VERSION).index.isin(v.set_index(CLAVE_VERSION).index)
    comprobar("Todo resultado tiene su versión", huerfanos.sum() == 0, f"{huerfanos.sum()} huérfanos")
    comprobar("Todas las versiones son TI (CPV 72 o 48)", (v["cpv_72"] | v["cpv_48"]).all())
    comprobar("'updated' sin nulos", v["updated"].notna().all())
    comprobar("Importes positivos o nulos", (v["importe_sin_iva"].dropna() > 0).all())
    comprobar("Ofertas no negativas o nulas", (r["ofertas"].dropna() >= 0).all())
    comprobar("Una sola última versión por expediente", v.groupby("atom_id")["es_ultima_version"].sum().eq(1).all())
    columnas = v.columns.tolist() + r.columns.tolist()
    comprobar("Sin columnas de adjudicatario",
              not any("winning" in c.lower() or "adjudicatario" in c.lower() for c in columnas))
    comprobar("lote_id sin nulos", r["lote_id"].notna().all())
    comprobar("Órganos sin clave por debajo del 1 % de las versiones", v["organo_clave"].isna().mean() < 0.01,
              f"{100 * v['organo_clave'].isna().mean():.2f} %")
    return pd.DataFrame(comprobaciones)
