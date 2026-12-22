# Contrato de datos de la capa gold

**Estado:** versión 1 (18/12/2026; condiciones de uso ampliadas el 22/12) · Issue #29 · Base: PostgreSQL 15, esquema `gold` · Cifras con la silver de 13 meses (ZIP de 2025-10 a 2026-10)

Este documento dice qué garantiza la capa gold a quien la usa: las siguientes actividades (Estadística y ML) y el producto. Las reglas de construcción de cada columna están en [`modelo_datos.md`](modelo_datos.md); aquí se recoge lo que un consumidor necesita saber para usar cada tabla sin equivocarse.

## Condiciones generales

| Aspecto | Compromiso |
|---|---|
| Fuente | PLACSP, sindicación 643 (licitaciones de perfiles del contratante, sin contratos menores), filtrada a CPV 72 o 48. Ficha completa en [`entregas/01_python.md`](entregas/01_python.md) |
| Ventana | Ficheros mensuales de octubre de 2025 a octubre de 2026. Fecha de corte: última actualización de la ventana (31/10/2026 15:27 UTC) |
| Cobertura temporal | El feed vuelve a publicar un expediente antiguo cada vez que cambia, así que la ventana trae también historia anterior: las adjudicaciones de `v_lotes_cerrados` van de 2016 a octubre de 2026, y el 29,7 % es anterior a octubre de 2025. Esa historia antigua solo incluye expedientes que se actualizaron dentro de la ventana; sirve para las tasas históricas, no para medir la evolución anual |
| Actualización | **Diseñado:** mensual, con cada ZIP nuevo de PLACSP. **Implementado:** a mano, con tres comandos (`descargar.py`, `pipeline.py` y `base_datos.py`; README, pasos 4 y 5). La base se rehace entera en unos minutos; no hay cargas incrementales ni programación automática |
| Reproducibilidad | Mismos ZIP (SHA-256 en [`data/README.md`](../data/README.md)) dan las mismas filas. Repetir la carga no duplica nada |
| Importes | Euros, `NUMERIC(18,4)`. `importe_sin_iva` es el presupuesto base sin IVA. Importes ≤ 0 llegan como nulos (L3) |
| Fechas | `TIMESTAMPTZ` en UTC, salvo `fin_presentacion` y `ultimo_fin_presentacion`, que son `TIMESTAMP` en hora local de España, tal como vienen en el XML. `fecha_adjudicacion` es `DATE` |
| Códigos | Listas de códigos de PLACSP (estado 2.04, procedimiento 2.07, tipo de contrato 2.08, resultado 2.09), con su descripción en los catálogos. Un código fuera de catálogo hace fallar la carga |
| Privacidad | No hay adjudicatarios ni datos de personas físicas: el parser no lee `WinningParty`. Los órganos son organismos públicos |
| Cambios | Cualquier cambio de columnas, reglas o granularidad se anota en [`decisiones.md`](decisiones.md) y sube la versión de este contrato |

## Tablas

### `organo`

| | |
|---|---|
| Propósito | Órganos de contratación de las licitaciones de gold |
| Granularidad y clave | Un órgano por fila. PK `organo_id` (ID_PLATAFORMA del perfil del contratante) |
| Filas | 2.616 |
| Origen | Datos de la versión más reciente del órgano en `silver.versiones` |
| Garantías | Clave única; `nombre` y `origen_clave` siempre informados |

| Campo | Tipo | Unidad o valores | Nulos |
|---|---|---|---|
| `organo_id` | `VARCHAR(20)` | Identificador de PLACSP | 0 % |
| `nombre` | `VARCHAR(300)` | Nombre más reciente | 0 % |
| `dir3` | `VARCHAR(9)` | Código DIR3 | 30,2 % (no todos los órganos lo publican) |
| `nif` | `VARCHAR(9)` | NIF del organismo; no es único | 0 % |
| `tipo_organo` | `VARCHAR(2)` | Tipo de administración | 0 % |
| `origen_clave` | `VARCHAR(15)` | `ID_PLATAFORMA` o `nombre` (L7) | 0 % |

### `licitacion`

| | |
|---|---|
| Propósito | Una licitación TI con sus rasgos y su estado actual |
| Granularidad y clave | Un expediente por fila. PK `atom_id`. FK a `organo`, `cpv` y catálogos |
| Filas | 19.179 (7.457 con rasgos `en_plazo`, 11.722 con `primera_version`) |
| Origen | Rasgos de la primera versión en plazo o, si no la hay, de la primera versión. Estado y plazo vigente de la última versión |
| Garantías | `organo_id`, `procedimiento`, `tipo_contrato` y `cpv_principal` siempre informados; `importe_sin_iva` > 0 o nulo |

| Campo | Tipo | Unidad o valores | Nulos |
|---|---|---|---|
| `atom_id` | `VARCHAR(100)` | URL del expediente en el feed | 0 % |
| `expediente`, `titulo`, `enlace` | Texto | Datos descriptivos | 0 % |
| `organo_id` | `VARCHAR(20)` | FK a `organo` | 0 % |
| `procedimiento`, `tipo_contrato` | `VARCHAR(4)` | Códigos 2.07 y 2.08 | 0 % |
| `subtipo_contrato` | `VARCHAR(4)` | Código de subtipo | 0,3 % |
| `cpv_principal` | `CHAR(8)` | Código CPV | 0 % |
| `importe_sin_iva` | `NUMERIC(18,4)` | € sin IVA (mediana 82.645 €) | 0,7 % |
| `importe_con_iva`, `valor_estimado` | `NUMERIC(18,4)` | € | < 0,1 % |
| `importe_atipico` | `BOOLEAN` | Por encima del p99,9 de toda la ventana | 0 % |
| `nuts` / `lugar` | Texto | Lugar de ejecución | 0,2 % / 6,6 % |
| `duracion` + `duracion_unidad` | `NUMERIC(8,2)` + texto | Meses (`MON`), años (`ANN`) o días (`DAY`) | 5,4 % |
| `urgencia`, `sistema_contratacion` | `VARCHAR(2)` | Códigos de PLACSP | 0 % / 0,1 % |
| `n_lotes` | `SMALLINT` | Lotes anunciados; 0 si no hay lotes | 0 % |
| `fin_presentacion` | `TIMESTAMP` | Fin de plazo en la versión de rasgos, hora local. De los 30 plazos a partir de 2030, 29 son sistemas dinámicos de adquisición (`sistema_contratacion` 2), abiertos durante años; el otro es un sistema de homologación de proveedores con plazo hasta 2080, publicado con el código 0 | 19,7 % (casi todo en `primera_version`) |
| `fecha_rasgos` | `TIMESTAMPTZ` | Momento de la versión de rasgos | 0 % |
| `origen_rasgos` | Texto | `en_plazo` o `primera_version` | 0 % |
| `ultimo_estado` | `VARCHAR(4)` | Código 2.04 de la última versión | 0 % |
| `ultimo_fin_presentacion` | `TIMESTAMP` | Plazo vigente, hora local | 19,6 % |
| `ultima_actualizacion` | `TIMESTAMPTZ` | Última versión en la ventana | 0 % |
| `n_versiones`, `tiene_borrado` | Entero, booleano | Historia del expediente | 0 % |

### `lote`

| | |
|---|---|
| Propósito | Resultado final de cada lote |
| Granularidad y clave | Un lote por fila (no un adjudicatario). PK `atom_id` + `lote_id`. FK a `licitacion` y `cat_resultado` |
| Filas | 19.660 (998 desiertos, 18.339 adjudicados, 323 con otro resultado) |
| Origen | Versión más reciente con resultado del lote y, dentro de ella, la fila de menor `orden_resultado` |
| Garantías | Ningún lote duplicado; licitaciones sin resultado no tienen filas aquí (están pendientes, no son negativas) |

| Campo | Tipo | Unidad o valores | Nulos |
|---|---|---|---|
| `atom_id`, `lote_id` | Texto | `lote_id` = `0` si el expediente no tiene lotes | 0 % |
| `resultado` | `VARCHAR(4)` | Código 2.09 | 0 % |
| `ofertas` | `SMALLINT` | Ofertas recibidas | 1,5 % (casi todo en resultados `otro`) |
| `fecha_adjudicacion` | `DATE` | | 0 % |
| `importe_adjudicacion_sin_iva` | `NUMERIC(18,4)` | € sin IVA | 6,7 % |
| `n_resultados` | `SMALLINT` | Filas de resultado del lote; > 1 en 214 acuerdos marco (máx. 59) | 0 % |
| `fecha_resultado` | `TIMESTAMPTZ` | Versión de la que sale el resultado | 0 % |

### `cpv`, `licitacion_cpv` y catálogos

| Tabla | Granularidad y clave | Filas | Uso |
|---|---|---|---|
| `cpv` | Un código CPV. PK `cpv`, con su `division` | 2.185 | Filtrar por familia de CPV |
| `licitacion_cpv` | Licitación y CPV. PK `atom_id` + `cpv`; `es_principal` marca el principal | 42.631 | Filtrar por CPV con `EXISTS`. **No unir con `lote`**: multiplica filas (19.660 → 47.796) |
| `cat_estado`, `cat_procedimiento`, `cat_tipo_contrato`, `cat_resultado` | Un código por fila | 6, 15, 11, 11 | Descripciones; `es_negociado` y `categoria` (desierto, adjudicado u otro) |

## Vistas

| Vista | Granularidad | Filas | Consumidor | Qué garantiza |
|---|---|---|---|---|
| `v_lotes_cerrados` | Lote desierto o adjudicado con objetivo conocido | 19.336 | Estadística, tasas históricas | Definición única de `baja_concurrencia` (desierto o 0-1 ofertas) |
| `v_lotes_modelo` | Lote cerrado de una licitación con rasgos `en_plazo` | 6.522 (6.201 en procedimientos abiertos) | ML | Rasgos solo de la versión en plazo; del resultado solo salen el objetivo y su fecha |
| `v_tasa_organo_mes` | Órgano y mes de adjudicación | 9.792 | ML y producto | Lotes cerrados y con baja concurrencia por mes, para calcular tasas sin mirar al futuro |
| `v_radar_abiertos` | Licitación publicada con plazo abierto en la fecha de corte | 410 (372 en procedimientos abiertos) | Producto | Rasgos, plazo vigente y tasa histórica del órgano y del procedimiento; tasa vacía (9 %) si el órgano no tiene historial |

## Condiciones de uso

### Estadística

- La unidad es el **lote**, no la fila de resultado: contar resultados da otra tasa (ver [`decisiones.md`](decisiones.md), 08/12).
- `v_lotes_cerrados` describe los lotes **resueltos** en la ventana, no las licitaciones publicadas en ella (censura temporal). Hay que decirlo al presentar tasas.
- Los negociados sin publicidad tienen un 96 % de baja concurrencia por el propio procedimiento: se separan siempre.
- Solo un 5,2 % de los lotes queda desierto; analizar «desierto» solo es posible con muestras grandes.

### ML

- Se entrena **solo con `v_lotes_modelo`** y, en el MVP, con procedimientos abiertos (`procedimiento` 1 y 9).
- **No son rasgos:** `resultado`, `ofertas`, `fecha_adjudicacion` y todo lo que empieza por `ultimo_` o `ultima_`, `n_versiones` y `tiene_borrado`.
- `importe_atipico` usa un umbral calculado con toda la ventana; para el modelo se recalcula solo con los datos de entrenamiento.
- La tasa histórica de un órgano para un lote se calcula con `v_tasa_organo_mes` usando solo los meses anteriores a su `fecha_rasgos`. La vista agrupa por fecha de adjudicación, no de publicación: para un cálculo estricto hay que usar solo los resultados que ya habían salido en el feed, como hace la consulta 2b de [`05_consultas_uso.sql`](../sql/05_consultas_uso.sql).
- La validación es temporal, ordenando por `fecha_rasgos`. En los últimos meses de la ventana solo constan los lotes resueltos rápido, y en esos la baja concurrencia está sobrerrepresentada: hay que tenerlo en cuenta al elegir el periodo de validación ([`proyecto.md`](proyecto.md), limitaciones).
- Los procedimientos restringidos casi no tienen versión en plazo en el feed (7 lotes en `v_lotes_modelo`), así que el modelo no sirve para ellos.

### Producto

- El radar se alimenta de `v_radar_abiertos` y se actualiza con cada carga mensual: entre cargas puede haber licitaciones nuevas que no aparecen. El feed diario queda fuera del MVP.
- Una tasa vacía se muestra como «sin historial», no como 0 %.
- `tasa_baja_organo` incluye todos los procedimientos, también los negociados, que la suben. Hay que decirlo al mostrarla hasta que se separe por procedimiento ([`02_sql.md`](entregas/02_sql.md), limitaciones).
- Hay comunidades con cobertura parcial (plataformas autonómicas); el producto debe avisarlo.

## Controles

Los controles que verifican este contrato (claves, nulos, claves foráneas, recuentos de cada JOIN y reconciliación con silver) están en [`sql/04_validar_gold.sql`](../sql/04_validar_gold.sql), con sus resultados en [`02_sql.md`](entregas/02_sql.md) (#26). Los recuentos de los JOIN ya comprobados están en [`modelo_datos.md`](modelo_datos.md).
