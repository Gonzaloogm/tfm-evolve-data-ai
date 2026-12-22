# Datos del proyecto

Los datos originales y procesados **no se suben al repositorio** (ver `.gitignore`). Esta guía explica cómo obtenerlos y regenerarlos. Solo se versionan las muestras pequeñas de `data/muestras/`.

## Fuente

**Plataforma de Contratación del Sector Público (PLACSP)**, Ministerio de Hacienda. Ficheros mensuales de la sindicación 643: *licitaciones publicadas en los perfiles del contratante ubicados en PLACSP, excluyendo los contratos menores*.

- Página oficial: [licitaciones publicadas en PLACSP](https://www.hacienda.gob.es/es-es/gobiernoabierto/datos%20abiertos/paginas/licitaciones_plataforma_contratacion.aspx)
- Condiciones de reutilización: [condiciones generales de datos abiertos de Hacienda](https://www.hacienda.gob.es/es-ES/GobiernoAbierto/Datos%20Abiertos/paginas/Datosabiertos.aspx). Hay que citar la fuente y la fecha de actualización, no alterar ni desnaturalizar la información ni sugerir respaldo institucional. El detalle está en la ficha de [`docs/entregas/01_python.md`](../docs/entregas/01_python.md).

## Cómo obtener la muestra

**Opción automática** (recomendada). Desde la raíz del repositorio:

```bash
python src/radar/descargar.py 202609 202610
```

El script descarga los ZIP en `data/raw/placsp/`, no repite los que ya existen, comprueba que lo descargado es un ZIP válido y anota su SHA-256 y la fecha en `data/raw/placsp/descargas.csv` (que tampoco se sube). Acepta periodos mensuales (`AAAAMM`) y anuales (`AAAA`, para años cerrados). Comprueba en la página oficial qué ficheros están publicados.

Si falla la descarga (periodo aún no publicado, error de certificado en algunas redes o petición rechazada por el servidor), descarga los ZIP con el navegador como se explica abajo y ejecuta después el mismo comando: detectará los ficheros y solo calculará su SHA-256.

**Opción manual:**

1. Descarga los dos ZIP mensuales (≈300 MB y ≈190 MB) desde el navegador:
   - `https://contrataciondelestado.es/sindicacion/sindicacion_643/licitacionesPerfilesContratanteCompleto3_202609.zip`
   - `https://contrataciondelestado.es/sindicacion/sindicacion_643/licitacionesPerfilesContratanteCompleto3_202610.zip`
2. Guárdalos **sin descomprimir** en `data/raw/placsp/`.
3. Comprueba que son los mismos ficheros usados en el análisis (SHA-256):
   - `202609`: `1d3730f0c8c77642f142fbe268ca802cb6af89443e615d8ba2bc68c57dd6d500`
   - `202610`: `ff33e8c0bd02fbd900589131137d7a2728a8f433c7e851a26edc8deb7b7afc4f`

   En macOS o Linux: `shasum -a 256 data/raw/placsp/*.zip`. En Windows: `Get-FileHash data\raw\placsp\*.zip`.

   PLACSP puede regenerar los ficheros mensuales. Si el hash no coincide, el resultado puede variar ligeramente; anota la fecha de descarga.

## Ficheros usados

Los 13 ZIP mensuales de la Actividad 2 (de octubre de 2025 a octubre de 2026). Los de la Actividad 1 son los dos últimos. Para descargarlos todos:

```bash
python src/radar/descargar.py 202510 202511 202512 202601 202602 202603 202604 202605 202606 202607 202608 202609 202610
```

| Periodo | Tamaño | SHA-256 | Descarga |
|---|---|---|---|
| `202510` | 182 MB | `83711c7e7e9a1367f5bfe2e704dd34cc281997c1c83dceae0d44a1f550bee898` | 10/12/2026 |
| `202511` | 217 MB | `0f9b52eceafee0313dbc9962caf058e2c060169675103fa7cd3b9eddf7936bcd` | 10/12/2026 |
| `202512` | 179 MB | `e70bd18cf02e179086644fc4e2e31ce7c45b279a8d4527d76c147c1e42971756` | 10/12/2026 |
| `202601` | 159 MB | `7ce450e8acaeda88bd2c0f0f79193c7ae68d2fbf842dc9634f82bd84a357c796` | 10/12/2026 |
| `202602` | 168 MB | `b3414e3c08dae6fd230d980be937aac61d474cda531e2a23c6555e47914bd05e` | 10/12/2026 |
| `202603` | 195 MB | `82146676d60a58bbd3041883ddcf35ba09ec2361a7e3085a7af49c959a32e77d` | 10/12/2026 |
| `202604` | 183 MB | `0ee7d079f41ac0c130d1fefc6cc01a72b3e1acbfc7ec37d47233bac18ed63ccd` | 10/12/2026 |
| `202605` | 198 MB | `318179b51f525a3d70d067c25b7cbe285a618d125599b9a6aa1caa6b9ebe5d79` | 10/12/2026 |
| `202606` | 216 MB | `bedeeaa85527fa111b29ad6fb9391523820624b2dac2884599c3c710b700024a` | 10/12/2026 |
| `202607` | 192 MB | `30f65786e0d0cf7fe60662257bfb732bf0e09c592c06eeacc9b91a73a8b0f29a` | 10/12/2026 |
| `202608` | 160 MB | `8102117be989b4c8289f731281da12f8bd25eb102a403a3bd464f43989e51b05` | 10/12/2026 |
| `202609` | 303 MB | `1d3730f0c8c77642f142fbe268ca802cb6af89443e615d8ba2bc68c57dd6d500` | 15/11/2026 |
| `202610` | 194 MB | `ff33e8c0bd02fbd900589131137d7a2728a8f433c7e851a26edc8deb7b7afc4f` | 15/11/2026 |

Comprueba los hashes con `shasum -a 256 data/raw/placsp/*.zip` (en Windows, `Get-FileHash`). Si PLACSP regenera un fichero, el hash cambia y las cifras pueden variar ligeramente.

## Cómo generar la capa silver

Desde la raíz del repositorio, con el entorno instalado (`pip install -r requirements.txt`).

**Actividad 2 (13 meses, de octubre de 2025 a octubre de 2026).** Descarga los 13 ZIP con `descargar.py` y ejecuta:

```bash
python src/radar/pipeline.py 202510 202610
```

El script lee cada ZIP una sola vez y guarda lo extraído en `data/raw/placsp/extraido/<AAAAMM>/`, así que al añadir un mes solo se lee ese. Después aplica la limpieza de `src/radar/limpieza.py` (los pasos L1 a L6 del notebook, sin cambios, más L7 y L8), comprueba la silver y solo la escribe si todas las comprobaciones pasan. Sin argumentos usa todos los ZIP de la carpeta. La primera vez tarda unos 30 segundos por mes; con la extracción hecha, un par de segundos.

**Actividad 1 (septiembre y octubre de 2026).** El notebook documenta el proceso con el EDA:

```bash
jupyter nbconvert --to notebook --execute --inplace notebooks/01_python.ipynb
```

Los dos escriben los mismos ficheros en `data/silver/`. `placsp_ti_resumen.json` indica con qué ZIP se generó la silver: antes de cargar gold, comprueba que son los 13 meses y, si no, vuelve a lanzar el pipeline. Con los ZIP de septiembre y octubre, el pipeline da exactamente la silver del notebook, más las columnas nuevas de L7 y L8.

## Cómo generar la capa gold

Gold no es un fichero: es el esquema `gold` de una base de datos PostgreSQL 15 que se levanta con Docker. Hace falta la silver de 13 meses y un `.env` copiado de `.env.example`, con la contraseña cambiada antes del primer arranque. Desde la raíz del repositorio:

```bash
docker compose up -d --wait
python src/radar/base_datos.py
```

`base_datos.py` crea las tablas, carga los catálogos y la silver y genera gold y sus vistas con los scripts de `sql/`. Se puede repetir las veces que haga falta: rehace la base desde cero y, si algo falla, la deja como estaba.

### Dónde está la base

| Qué | Dónde |
|---|---|
| Servidor | Contenedor `radar-postgres`, definido en [`docker-compose.yml`](../docker-compose.yml) |
| Conexión | `localhost`, puerto `5433`, base `radar`, con el usuario y la contraseña de tu `.env` |
| Datos en disco | Volumen de Docker `radar_pgdata` (unos 115 MB), fuera de la carpeta del repositorio |
| Esquema `silver` | Copia de los dos parquet de `data/silver/`: tablas `versiones` y `resultados` |
| Esquema `gold` | Tablas y vistas del proyecto |

`docker compose down` para la base y conserva los datos. `docker compose down -v` borra también el volumen; para recuperarla se repiten los dos comandos de arriba. La base no se sube al repositorio.

### Tablas y vistas de gold

| Objeto | Una fila por | Filas |
|---|---|---:|
| `organo` | Órgano de contratación | 2.616 |
| `licitacion` | Licitación, con los datos de su primera versión en plazo | 19.179 |
| `lote` | Lote, con su resultado final | 19.660 |
| `cpv` / `licitacion_cpv` | Código CPV / licitación y CPV | 2.185 / 42.631 |
| `cat_estado`, `cat_procedimiento`, `cat_tipo_contrato`, `cat_resultado` | Código de PLACSP | 6, 15, 11, 11 |
| `v_lotes_cerrados` (vista) | Lote resuelto, con la variable objetivo | 19.336 |
| `v_lotes_modelo` (vista) | Lote para entrenar el modelo | 6.522 |
| `v_tasa_organo_mes` (vista) | Órgano y mes de adjudicación | 9.792 |
| `v_radar_abiertos` (vista) | Licitación con el plazo abierto | 410 |

Son las cifras de la carga de octubre de 2025 a octubre de 2026. Para comprobar que la tuya está bien, ejecuta [`sql/04_validar_gold.sql`](../sql/04_validar_gold.sql). Columnas, tipos y condiciones de uso: [`docs/contrato_datos.md`](../docs/contrato_datos.md). Modelo y diagrama: [`docs/modelo_datos.md`](../docs/modelo_datos.md).

## Estructura local

| Carpeta | Contenido | ¿En git? |
|---|---|---|
| `data/raw/placsp/` | ZIP originales, sin modificar | No |
| `data/raw/placsp/extraido/` | Tablas extraídas de los ZIP, como texto y sin limpiar (parquet). Las del notebook en la raíz y las del pipeline en una subcarpeta por mes. Se regeneran desde los ZIP | No |
| `data/silver/` | Capa silver: datos limpios de licitaciones TI (parquet) y resumen JSON | No |
| Volumen `radar_pgdata` de Docker | Base de datos PostgreSQL con los esquemas `silver` y `gold` | No |
| `data/muestras/` | Muestras en CSV para revisar sin ejecutar: 200 expedientes de la silver (`placsp_ti_*`), 100 licitaciones del radar y 200 lotes del conjunto de entrenamiento (`gold_*`) | **Sí** |

## Capa silver

Alcance: versiones de expedientes con algún CPV **72** (servicios TI) o **48** (paquetes de software) presentes en los ZIP usados: de octubre de 2025 a octubre de 2026 con el pipeline, septiembre y octubre de 2026 con el notebook de la Actividad 1.

### `placsp_ti_versiones.parquet` — una fila por versión de expediente (`atom_id` + `updated`)

| Campo | Tipo | Descripción |
|---|---|---|
| `atom_id` | texto | Identificador del expediente en el feed (URL). Clave junto a `updated` |
| `updated` | fecha y hora (UTC) | Momento de publicación de esta versión |
| `expediente` | texto | Número de expediente del órgano (`ContractFolderID`) |
| `titulo`, `enlace` | texto | Título y enlace público de la licitación |
| `estado`, `estado_desc` | texto | Estado de la versión (PUB en plazo, EV, ADJ, RES, ANUL, PRE) |
| `organo_nombre`, `organo_id`, `tipo_organo` | texto | Órgano de contratación (organismo público) e identificador: DIR3 o, si falta, NIF. Un mismo NIF puede corresponder a varios órganos (ver `docs/decisiones.md`, 08/12/2026) |
| `organo_plataforma`, `organo_dir3`, `organo_nif` | texto | Identificadores del órgano por separado: perfil del contratante en PLACSP (`ID_PLATAFORMA`), DIR3 y NIF |
| `organo_clave`, `organo_clave_origen` | texto | Clave del órgano para gold (L7): `ID_PLATAFORMA`, o el de su nombre exacto si la versión no lo trae y el nombre corresponde a un único perfil. Origen: `ID_PLATAFORMA` o `nombre`; nula si no se puede asignar. Solo en la silver del pipeline |
| `tipo_contrato`, `tipo_contrato_desc`, `subtipo_contrato` | texto | Tipo de contrato (servicios, suministros...) |
| `importe_sin_iva`, `importe_con_iva`, `valor_estimado` | decimal (€) | Presupuesto base de licitación y valor estimado. Nulo si falta o es ≤ 0 |
| `importe_invalido`, `importe_atipico` | booleano | Importe ≤ 0 original / importe por encima del percentil 99,9 |
| `moneda` | texto | Moneda del importe |
| `nuts`, `lugar` | texto | Lugar de ejecución (código NUTS y nombre) |
| `duracion`, `duracion_unidad` | decimal / texto | Duración prevista y su unidad (MON, ANN, DAY) |
| `cpv_principal`, `cpv_division`, `cpvs` | texto | CPV principal (8 dígitos), su división y todos los CPV separados por `\|` |
| `cpv_72`, `cpv_48` | booleano | Tiene algún CPV de la división 72 / 48 |
| `procedimiento`, `procedimiento_desc`, `procedimiento_negociado` | texto / booleano | Procedimiento de adjudicación |
| `urgencia`, `sistema_contratacion` | texto | Tramitación y sistema de contratación |
| `fin_presentacion` | fecha y hora | Fin del plazo de presentación de ofertas |
| `n_lotes` | entero | Número de lotes |
| `n_version`, `versiones_en_muestra` | entero | Orden de la versión y número de versiones del expediente en la muestra |
| `es_primera_version`, `es_ultima_version` | booleano | Primera / última versión del expediente dentro de la muestra |
| `es_primera_en_plazo` | booleano | Primera versión en estado PUB: **lo que se sabía mientras la licitación estaba abierta** |
| `tiene_borrado` | booleano | El expediente tiene un aviso de borrado en el feed |
| `archivo` | texto | ZIP mensual de origen |

### `placsp_ti_resultados.parquet` — una fila por resultado de lote (`atom_id` + `updated` + `orden_resultado`)

| Campo | Tipo | Descripción |
|---|---|---|
| `atom_id`, `updated` | texto / fecha | Versión a la que pertenece (clave externa a versiones) |
| `orden_resultado`, `lote` | entero / texto | Orden del resultado en la versión e identificador del lote (vacío si el expediente no está dividido en lotes) |
| `lote_id` | texto | Identificador del lote para gold (L8): `lote`, o `0` si el expediente no tiene lotes. Gold agrupa por `atom_id` + `lote_id`: en un acuerdo marco hay una fila de resultado por adjudicatario. Solo en la silver del pipeline |
| `resultado`, `resultado_desc` | texto | Resultado (3 desierto, 8 adjudicado, 9 formalizado...) |
| `ofertas` | entero | Ofertas recibidas (`ReceivedTenderQuantity`) |
| `adjudicado_sin_ofertas` | booleano | Adjudicado con 0 ofertas: inconsistente, se marca |
| `fecha_adjudicacion` | fecha | Fecha de adjudicación |
| `importe_adjudicacion_sin_iva` | decimal (€) | Importe de adjudicación sin IVA |
| `archivo` | texto | ZIP mensual de origen |

**Privacidad:** no se guardan adjudicatarios, que pueden ser personas físicas. Los órganos de contratación son organismos públicos.

**Etiquetas de códigos:** las columnas `*_desc` se generan a partir de las equivalencias definidas en `src/radar/codigos.py`, según las listas de códigos que cita cada XML de la sindicación: estado 2.04, procedimiento 2.07, tipo de contrato 2.08 y resultado 2.09. Los análisis utilizan siempre los códigos originales.
