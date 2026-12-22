# Actividad 2 · SQL: modelo relacional y capa gold

**Proyecto:** Radar de Oportunidades · **Equipo:** Gonzalo Gardón Martín, Vanessa Carnero Olivares, Ricardo Jiménez Fosado · **Fecha:** 22/12/2026

**Evidencias:** proyecto [`docs/proyecto.md`](../proyecto.md) · modelo [`docs/modelo_datos.md`](../modelo_datos.md) · contrato [`docs/contrato_datos.md`](../contrato_datos.md) · scripts [`sql/`](../../sql/) · carga [`src/radar/base_datos.py`](../../src/radar/base_datos.py) · pipeline [`src/radar/pipeline.py`](../../src/radar/pipeline.py) · entorno [`docker-compose.yml`](../../docker-compose.yml) · decisiones [`docs/decisiones.md`](../decisiones.md)

## 1. Objetivo

Construir la capa gold del Radar de Oportunidades en una base de datos relacional: un modelo que una, para cada lote de una licitación TI, **lo que se sabía mientras estaba en plazo** con **lo que pasó al final**. Es lo que pidió el feedback de la Actividad 1: más histórico y empezar por esa unión, para comprobar si el radar habría ayudado en el momento de decidir, empezando por los procedimientos abiertos.

## 2. Entrada

| Capa | Contenido | Cómo se genera |
|---|---|---|
| Raw | 13 ZIP mensuales de PLACSP (sindicación 643), de octubre de 2025 a octubre de 2026, 2,4 GB. SHA-256 en [`data/README.md`](../../data/README.md) | `src/radar/descargar.py` |
| Silver | 61.352 versiones de 19.197 expedientes TI (CPV 72 o 48) y 43.224 resultados de 19.673 lotes | `src/radar/pipeline.py`: extracción, limpieza L1-L8 y 11 validaciones |

La limpieza es la de la Actividad 1, pasada del notebook a `src/radar/limpieza.py` sin cambiar las reglas: con los mismos dos ZIP, el pipeline da exactamente la silver del notebook. Se añaden dos pasos: **L7** (clave del órgano, `ID_PLATAFORMA`) y **L8** (identificador de lote, `0` si el expediente no tiene lotes).

## 3. Diseño

El modelo completo, con el diagrama entidad-relación, está en [`modelo_datos.md`](../modelo_datos.md). Decisiones principales:

| Decisión | Por qué |
|---|---|
| **Granularidad: el lote**, no la fila de resultado | Un acuerdo marco con varios adjudicatarios tiene varias filas del mismo lote (hasta 59). Contar filas cambiaba las tasas (sección 7) |
| **Rasgos de la primera versión en plazo** | Es lo que veía una empresa al decidir si presentarse. Las licitaciones sin versión en plazo dentro de la ventana toman la primera versión, quedan marcadas en `origen_rasgos` y no entran en el entrenamiento |
| **Resultado final: la versión más reciente con resultado del lote** | Las ofertas y la fecha de adjudicación no cambian entre filas de un mismo lote y versión |
| **Lo calculado va en vistas** | Las tablas guardan hechos. La variable objetivo se define una sola vez (`v_lotes_cerrados`) y el resto de vistas la reutilizan |
| **Vistas normales, no materializadas** | El radar de abiertas tiene que reflejar la última carga; un dato viejo haría daño. Las tasas históricas podrían materializarse, pero la base se rehace entera con cada carga mensual y calcularlas tarda menos de un segundo |
| **PostgreSQL 15 en Docker, un esquema por capa** (`silver` y `gold`) | Es el entorno del curso y la base se reconstruye igual en cualquier equipo. Las capas de la arquitectura medallón se ven también dentro de la base. Se valoró Databricks y se deja para más adelante ([decisiones](../decisiones.md), 22/12) |

```text
silver.versiones ─┐                    ┌─ organo ──┐
                  ├─ 02_generar_gold ──┤  licitacion ─── lote          03_vistas
silver.resultados ┘                    └─ cpv · licitacion_cpv ─────►  v_lotes_cerrados · v_lotes_modelo
                                          catálogos                    v_tasa_organo_mes · v_radar_abiertos
```

## 4. Construcción

| Paso | Script | Qué hace |
|---|---|---|
| 1 | `docker compose up -d --wait` | Levanta PostgreSQL 15.20 con un volumen propio. Usuario y contraseña en un `.env` que no se sube |
| 2 | [`sql/01_crear_tablas.sql`](../../sql/01_crear_tablas.sql) | Crea los esquemas y las tablas con tipos, claves primarias y foráneas y restricciones `CHECK` |
| 3 | [`src/radar/base_datos.py`](../../src/radar/base_datos.py) | Carga los catálogos desde `codigos.py` y la silver con `COPY`, y comprueba que las filas cuadran con el parquet |
| 4 | [`sql/02_generar_gold.sql`](../../sql/02_generar_gold.sql) | Rellena `organo`, `cpv`, `licitacion`, `licitacion_cpv` y `lote` con SQL a partir del esquema `silver` |
| 5 | [`sql/03_vistas.sql`](../../sql/03_vistas.sql) | Crea las cuatro vistas |

`base_datos.py` ejecuta los pasos 2 a 5 en **una sola transacción**: si algo falla, no queda nada a medias. Repetirlo rehace la base sin duplicar filas. Todas las reglas de gold están escritas en SQL, numeradas y versionadas en git, que es la misma práctica que herramientas como dbt aplican en empresa.

## 5. Controles

- **En la carga:** el pipeline no escribe la silver si falla alguna de sus 11 validaciones, y `base_datos.py` deshace todo si las filas cargadas no cuadran con el parquet. Las restricciones de la base (claves primarias y foráneas, `NOT NULL`, `CHECK`) hacen fallar la carga ante un duplicado, un código fuera de catálogo o un importe ≤ 0.
- **Recuento de filas en cada JOIN:** comprobado y documentado en [`modelo_datos.md`](../modelo_datos.md). Ningún JOIN de las vistas pierde ni multiplica lotes; el único que multiplica (lote con CPV, de 19.660 a 47.796 filas) no se usa en ninguna vista.
- **Reconstrucción desde cero:** el 18/12, desde un clon limpio del repositorio y los ZIP originales, la silver salió idéntica (todas las columnas y tipos) y gold dio exactamente los mismos recuentos. La prueba en otro equipo está en curso (#28).

### Controles de calidad de gold

[`sql/04_validar_gold.sql`](../../sql/04_validar_gold.sql) devuelve una fila por control con el resultado esperado, el obtenido y si coinciden. **Los 30 controles cuadran** (22/12):

| Bloque | Qué comprueba | Controles | Esperado | Obtenido |
|---|---|---:|---|---|
| Unicidad | Claves repetidas en las cuatro tablas y un solo CPV principal por licitación | 5 | 0 | 0 |
| Nulos | Campos obligatorios, variable objetivo e importes ≤ 0 | 4 | 0 | 0 |
| Rangos | Ofertas negativas, adjudicaciones posteriores al corte y plazos anteriores a 2000 | 3 | 0 | 0 |
| Rangos | Plazos a partir de 2030 que no son de un sistema dinámico | 1 | 1 | 1 |
| Claves foráneas | Registros sin correspondencia, con `LEFT JOIN … IS NULL` | 6 | 0 | 0 |
| JOIN | `v_lotes_cerrados`: lotes desiertos y adjudicados con ofertas | 1 | 19.336 | 19.336 |
| JOIN | `v_lotes_modelo`: lotes cerrados con versión en plazo | 1 | 6.522 | 6.522 |
| JOIN | Suma de `v_tasa_organo_mes`: no pierde ni duplica lotes | 1 | 19.336 | 19.336 |
| JOIN | Licitaciones repetidas en `v_radar_abiertos` | 1 | 0 | 0 |
| JOIN | `lote` con `licitacion_cpv`: multiplica filas, como se espera | 1 | 47.796 | 47.796 |
| Silver y gold | Licitaciones: expedientes de silver con órgano | 1 | 19.179 | 19.179 |
| Silver y gold | Lotes de esas licitaciones | 1 | 19.660 | 19.660 |
| Silver y gold | Filas de resultado resumidas en los lotes | 1 | 20.911 | 20.911 |
| Silver y gold | Órganos con licitaciones | 1 | 2.616 | 2.616 |
| Constantes | `moneda` y `adjudicado_sin_ofertas` siguen con un solo valor en silver | 2 | 1 | 1 |

- **Los esperados se calculan con otra consulta**, no son cifras escritas a mano, así que los controles valen también para la próxima carga. La excepción es el plazo a partir de 2030: es un sistema de homologación de proveedores abierto hasta 2080, revisado y correcto.
- **Lotes que se pierden:** de los 19.660 lotes, 324 no llegan a `v_lotes_cerrados`: 323 con otro resultado (desistimiento o renuncia) y 1 adjudicado sin número de ofertas. Es a propósito, porque no se pueden etiquetar.
- **Los controles detectan errores:** en una transacción que después se deshizo se borró un lote, se añadió un órgano sin licitaciones y se cambió un plazo a 1990. Fallaron los cuatro controles afectados.

**Licitaciones en plazo sin resultado.** Son 1.731 y no son un error: la mayoría son recientes y aún no se han resuelto.

| Mes de publicación | En plazo | Sin resultado | % |
|---|---:|---:|---:|
| Octubre de 2025 a mayo de 2026 | 4.820 | 340 | 7,1 % |
| Junio de 2026 | 651 | 119 | 18,3 % |
| Julio de 2026 | 575 | 162 | 28,2 % |
| Agosto de 2026 | 368 | 164 | 44,6 % |
| Septiembre de 2026 | 401 | 326 | 81,3 % |
| Octubre de 2026 | 609 | 593 | 97,4 % |

*Quedan fuera de la tabla 26 licitaciones de septiembre de 2021, todas sin resultado, y 7 de septiembre de 2025, con 1 sin resultado.*

## 6. Resultados

| Objeto | Filas | Comentario |
|---|---:|---|
| `organo` | 2.616 | Órganos de las licitaciones de gold |
| `licitacion` | 19.179 | 19.197 expedientes menos 18 sin órgano (todos de 2021) |
| `lote` | 19.660 | 998 desiertos, 18.339 adjudicados y 323 con otro resultado (desistimiento, renuncia) |
| `licitacion_cpv` / `cpv` | 42.631 / 2.185 | 2,2 CPV por licitación de media |
| `v_lotes_cerrados` | 19.336 | Lotes con objetivo conocido |
| `v_lotes_modelo` | **6.522** | Conjunto de entrenamiento sin fuga: **6.201** en procedimientos abiertos, frente a 97 expedientes en la Actividad 1 |
| `v_radar_abiertos` | **410** | Licitaciones publicadas con el plazo abierto a 31/10/2026 (372 en procedimientos abiertos) |

En los 6.201 lotes de procedimientos abiertos del conjunto de entrenamiento, el **42,8 %** tuvo baja concurrencia y el 6,8 % quedó desierto. Hay casos suficientes de las dos clases para entrenar.

### Consultas de uso

[`sql/05_consultas_uso.sql`](../../sql/05_consultas_uso.sql) responde a los usos del producto. Cada consulta lleva escrito el resultado esperado y el obtenido:

| Consulta | Esperado | Obtenido |
|---|---|---|
| 1. ¿Qué licitaciones abiertas merecen una mirada hoy? | Una lista corta, ordenada por la tasa del órgano | De las 372 abiertas en procedimientos abiertos, 268 tienen un órgano con al menos 5 lotes cerrados. Las 15 primeras, con tasas del 80 al 100 % |
| 2. ¿Habría ayudado el radar al decidir? | Más baja concurrencia cuanto más alta es la tasa del órgano | Se cumple, pero la señal es débil (detalle abajo) |
| 3. ¿Dónde se concentra la baja concurrencia? | Negociado sin publicidad muy por encima; abiertos y restringidos, del 40 al 50 % | Negociado sin publicidad, 95-96 %; abiertos y restringidos, 38-47 %, con los suministros por encima de los servicios |
| 4. ¿Qué órganos compran mucho TI con poca competencia? | Órganos con muchos lotes y una tasa por encima de la media | 15 órganos con 30 lotes o más y tasas del 59 al 100 %, sobre todo puertos, universidades y mutuas |

**¿Habría ayudado el radar?** Se toman los 1.775 lotes de procedimientos abiertos publicados de marzo a mayo de 2026. Para cada uno se calcula la tasa histórica de su órgano solo con los meses anteriores y se compara con lo que pasó después. La consulta 2b repite el cálculo de otras dos formas, para ver si el resultado depende de cómo se calcula la tasa:

| Tasa histórica del órgano | Consulta 2 | Solo resultados ya publicados | Solo procedimientos abiertos |
|---|---|---|---|
| Alta (≥ 60 %) | **46,7 %** (381 lotes) | 49,1 % (350) | 50,6 % (180) |
| Media (30-60 %) | 42,8 % (568) | 42,4 % (576) | 44,8 % (578) |
| Baja (< 30 %) | **35,8 %** (120) | 32,3 % (124) | 37,9 % (190) |
| Sin historial (menos de 5 lotes) | 37,8 % (706) | 37,9 % (725) | 37,4 % (827) |

*Porcentaje de lotes que acabaron con baja concurrencia. La media de los 1.775 lotes es el 41,2 %.*

- **Ayuda algo, pero no basta.** Los lotes de órganos con tasa alta acaban con baja concurrencia más a menudo, y el orden se mantiene en las tres versiones. La diferencia es pequeña: la tasa del órgano es un punto de partida y el modelo tendrá que mejorarla con más rasgos.
- **El 40 % de los lotes no tiene historial suficiente** de su órgano. Para ellos el radar necesita otra información, como el procedimiento, el tipo de contrato o el importe.
- Falta comprobar si las diferencias son estadísticamente significativas, sobre todo en el grupo de tasa baja, que es pequeño. Corresponde a la Actividad 3.

### Muestra de gold

En [`data/muestras/`](../../data/muestras/): 100 filas de `v_radar_abiertos` y 200 de `v_lotes_modelo` en CSV, sin datos personales. El script incluye cómo volver a exportarlas.

## 7. Ajuste de las cifras de la Actividad 1

En la Actividad 1 la concurrencia se calculó sobre **filas de resultado** de la última versión de cada expediente. En un acuerdo marco con varios adjudicatarios, cada adjudicatario es una fila del mismo lote, así que el lote contaba varias veces. Recalculado sobre los mismos dos meses, contando cada lote una vez:

| Procedimiento | Actividad 1, por fila | Recalculado por lote | 13 meses, por lote |
|---|---|---|---|
| Abierto | 2.151 filas · 29,3 % | 1.565 lotes · **39,6 %** | 7.429 lotes · 41,9 % |
| Abierto simplificado | 854 · 43,2 % | 854 · 43,2 % | 4.640 · 43,8 % |
| Negociado sin publicidad | 562 · 95,7 % | 561 · 95,7 % | 2.844 · 96,0 % |
| Restringido | 521 · 43,2 % | 521 · 43,2 % | 3.620 · 43,6 % |
| **Total TI** | 4.275 · 43,6 % | 3.674 · **50,4 %** | 19.336 · 51,5 % |
| **Sin negociados** | 3.682 · 35,4 % | 3.082 · **42,0 %** | 16.422 · 43,8 % |

*Porcentaje de lotes con baja concurrencia (desierto o 0-1 ofertas). La tabla recoge los cuatro procedimientos principales; el resto solo cuenta en los totales.*

**Lectura:**
- El error estaba casi todo en el **procedimiento abierto**, donde se concentran los acuerdos marco con varios adjudicatarios: 2.151 filas eran 1.565 lotes. Los adjudicatarios extra de un acuerdo marco suelen venir de lotes con muchas ofertas, así que contar filas **rebajaba** la tasa: 29,3 % en vez de 39,6 %.
- Con 13 meses, las tasas por lote se mantienen muy parecidas a las de los dos meses recalculados. La conclusión de la Actividad 1 sigue en pie (la baja concurrencia es frecuente y varía por procedimiento), pero con una tasa más alta en abierto.
- Estas tasas describen los lotes **resueltos** en la ventana. La tasa del conjunto de entrenamiento (42,8 % en abiertos) se calcula sobre licitaciones con versión en plazo, que es la que usará el modelo.

## 8. Condiciones para las siguientes actividades

El [contrato de datos](../contrato_datos.md) fija, para cada tabla y vista, granularidad, clave, tipos, unidades, nulos medidos, origen y frecuencia de actualización. Lo esencial:

- **Estadística:** trabajar por lote y separar siempre los negociados.
- **ML:** entrenar solo con `v_lotes_modelo` y, en el MVP, con procedimientos abiertos. Del resultado solo sale el objetivo; las tasas históricas se calculan con meses anteriores a cada licitación, y la validación es temporal.
- **Producto:** el radar sale de `v_radar_abiertos` y se actualiza con cada carga mensual.

**Qué información falta todavía:**

| Falta | Para qué hace falta | Cuándo |
|---|---|---|
| Tasa del órgano separada por procedimiento | Que el valor que ve el usuario no esté inflado por los negociados | Ajustes de enero |
| Tasas por grupos (procedimiento, tipo de contrato, CPV) calculadas mes a mes | Licitaciones de órganos sin historial y baseline sin fuga del modelo | Actividades 3 y 4 |
| Nombre de los CPV y de las zonas NUTS | Filtros legibles en el panel; hoy solo hay códigos | Actividad 5 |
| Opinión de un responsable comercial (#5) | Confirmar que el radar cambia a qué licitaciones se presenta | Antes de cerrar el producto |

## 9. Limitaciones

- **Censura temporal.** Solo se pueden etiquetar los lotes ya resueltos, y los de baja concurrencia se resuelven antes (mediana de 30 días tras el fin del plazo, frente a 47). En los procedimientos abiertos publicados desde junio de 2026 la tasa sale del 48,8 %, frente al 41,3 % hasta mayo, porque aún faltan los que tardan más. 1.731 licitaciones con versión en plazo siguen sin resultado.
- **Historia anterior a la ventana:** el feed vuelve a publicar expedientes antiguos cuando cambian, y el 29,7 % de los lotes cerrados se adjudicó antes de octubre de 2025 (desde 2016). Suma historial a las tasas de cada órgano, pero solo incluye los expedientes que se actualizaron, así que no sirve para medir la evolución por años.
- **Cobertura geográfica parcial:** las plataformas autonómicas no están en esta sindicación (Cataluña reúne el 1,8 % de las licitaciones de gold).
- **Restringidos:** casi no tienen versión en plazo en el feed (7 lotes en el conjunto de entrenamiento), así que quedan fuera del modelo.
- **La tasa del órgano mezcla procedimientos.** `v_tasa_organo_mes` y `v_radar_abiertos` cuentan también los negociados, que casi siempre tienen baja concurrencia, y eso infla la tasa. En las 246 licitaciones abiertas con historial suficiente, la tasa media es del 50 %, frente al 42 % contando solo procedimientos abiertos. El orden de la consulta 2 no cambia, pero el valor que vería el usuario sí. Se propone separar la tasa por procedimiento en los ajustes de enero.
- **Fecha de adjudicación y fecha de publicación.** `v_tasa_organo_mes` agrupa por la fecha de adjudicación, y un resultado puede publicarse semanas después. Una parte de los «meses anteriores» no se conocía todavía. La consulta 2b mide el efecto: el resultado se mantiene.
- **Alcance por CPV:** entra cualquier licitación con algún CPV 72 o 48, aunque no sea el principal. En 1.322 de los 6.201 lotes abiertos del conjunto de entrenamiento, el CPV principal es de otra división. `cpv_division` permite separarlos.
- **Actualización mensual:** el radar no ve las licitaciones publicadas después de la última carga.

## 10. Cómo reproducir

Pasos 1, 4 y 5 del [README](../../README.md):

```bash
python src/radar/descargar.py 202510 202511 202512 202601 202602 202603 202604 202605 202606 202607 202608 202609 202610
python src/radar/pipeline.py 202510 202610
cp .env.example .env              # y cambiar la contraseña antes del primer arranque
docker compose up -d --wait
python src/radar/base_datos.py
docker compose cp sql/04_validar_gold.sql db:/tmp/
docker compose exec db psql -U radar -d radar -f /tmp/04_validar_gold.sql
```

Para consultar la base: TablePlus o pgAdmin en `localhost`, puerto `5433`, con los datos del `.env`.
