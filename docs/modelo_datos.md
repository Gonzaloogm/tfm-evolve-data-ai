# Modelo de datos de la capa gold

Estado: **final** (16/12/2026; borrador del 15/12) · Issue #23 · Motor: PostgreSQL 15 en Docker

La capa gold responde a la pregunta del producto: **¿qué licitaciones TI abiertas tienen más riesgo de quedarse con poca o ninguna competencia?** Para eso necesita, por cada lote, lo que se sabía mientras la licitación estaba en plazo y lo que pasó al final. Las tablas guardan hechos con su granularidad. Lo calculado (la variable objetivo y las tasas históricas) va en vistas, como se explicó en la clase del 01/12.

Todas las cifras de este documento salen de la silver de 13 meses (ZIP de 2025-10 a 2026-10, generada con `src/radar/pipeline.py`).

## Flujo dentro de PostgreSQL

```mermaid
flowchart LR
    S["silver<br/>parquet"] -->|"carga en Python<br/>(#24)"| ST[("esquema silver<br/>versiones · resultados")]
    ST -->|"02_generar_gold.sql<br/>(#25)"| G[("esquema gold<br/>organo · licitacion · lote<br/>cpv · licitacion_cpv · catálogos")]
    G -->|"03_vistas.sql<br/>(#25)"| V["v_lotes_cerrados · v_lotes_modelo<br/>v_tasa_organo_mes<br/>v_radar_abiertos"]
    G --> C["04_validar_gold.sql<br/>(#26)"]
    V --> U["05_consultas_uso.sql<br/>(#27)"]
```

La base tiene un esquema por capa, para que la arquitectura medallón se vea también dentro de PostgreSQL:

1. **`silver`**: Python copia las dos tablas de la silver tal cual en `silver.versiones` y `silver.resultados`. La carga vacía las tablas y las vuelve a llenar, así que repetirla no duplica filas.
2. **`gold`**: las tablas y vistas de este documento se rellenan con SQL a partir del esquema `silver`. Así todas las reglas quedan escritas en SQL y se pueden revisar en un único sitio.

El entorno se levanta con Docker (`docker compose up -d`), con la misma imagen de PostgreSQL que en clase. Usuario y contraseña van en un `.env` que no se sube al repositorio (#24).

## Diagrama entidad-relación

```mermaid
erDiagram
    organo ||--o{ licitacion : "convoca"
    licitacion ||--o{ lote : "tiene"
    licitacion ||--|{ licitacion_cpv : "se clasifica en"
    cpv ||--o{ licitacion_cpv : "clasifica"
    cat_procedimiento ||--o{ licitacion : "procedimiento"
    cat_tipo_contrato ||--o{ licitacion : "tipo"
    cat_estado ||--o{ licitacion : "último estado"
    cat_resultado ||--o{ lote : "resultado"

    organo {
        varchar organo_id PK "ID_PLATAFORMA"
        varchar nombre
        varchar dir3
        varchar nif
        varchar tipo_organo
        varchar origen_clave
    }
    licitacion {
        varchar atom_id PK
        varchar organo_id FK
        varchar procedimiento FK
        varchar tipo_contrato FK
        char cpv_principal FK
        numeric importe_sin_iva
        timestamptz fecha_rasgos
        timestamp fin_presentacion
        varchar origen_rasgos
        varchar ultimo_estado FK
    }
    lote {
        varchar atom_id PK, FK
        varchar lote_id PK
        varchar resultado FK
        smallint ofertas
        date fecha_adjudicacion
        smallint n_resultados
    }
    cpv {
        char cpv PK
        char division
    }
    licitacion_cpv {
        varchar atom_id PK, FK
        char cpv PK, FK
        boolean es_principal
    }
    cat_procedimiento {
        varchar codigo PK
        varchar descripcion
        boolean es_negociado
    }
    cat_tipo_contrato {
        varchar codigo PK
        varchar descripcion
    }
    cat_estado {
        varchar codigo PK
        varchar descripcion
    }
    cat_resultado {
        varchar codigo PK
        varchar descripcion
        varchar categoria
    }
```

En el diagrama solo aparecen las columnas principales. El detalle está en las tablas de abajo.

## Tablas

### `organo` · una fila por órgano de contratación

Clave: `organo_id` = ID_PLATAFORMA, que identifica el perfil del contratante (ver `decisiones.md`, 08/12). Son 2.616 órganos en gold.

| Columna | Tipo PostgreSQL | Nulo | Origen y regla |
|---|---|---|---|
| `organo_id` | `VARCHAR(20)` PK | No | `organo_clave` de la silver |
| `nombre` | `VARCHAR(300)` | No | Nombre de la versión más reciente: 25 órganos cambian de nombre en 13 meses |
| `dir3` | `VARCHAR(9)` | Sí | `organo_dir3` de la versión más reciente |
| `nif` | `VARCHAR(9)` | Sí | `organo_nif` de la versión más reciente. Varios órganos pueden compartir NIF, así que no es único |
| `tipo_organo` | `VARCHAR(2)` | Sí | Código de tipo de administración de la versión más reciente (26 órganos cambian) |
| `origen_clave` | `VARCHAR(15)` | No | `ID_PLATAFORMA` o `nombre` (L7) |

### `licitacion` · una fila por expediente (`atom_id`)

Las columnas de rasgos salen de **una sola versión** del expediente, la «versión de rasgos»:
- la **primera versión en plazo** (`es_primera_en_plazo`), si el expediente la tiene dentro de la ventana (7.464 expedientes en la silver, 7.457 en gold);
- si no la tiene, la **primera versión** de la ventana (11.733 en la silver, 11.722 en gold). Casi todos se publicaron antes de octubre de 2025 y aparecen ya adjudicados o resueltos. Sirven para las tasas históricas, pero **no para entrenar**, porque sus rasgos pueden traer información posterior al plazo. `origen_rasgos` los distingue.

| Columna | Tipo PostgreSQL | Nulo | Origen y regla |
|---|---|---|---|
| `atom_id` | `VARCHAR(100)` PK | No | Identificador del expediente en el feed (máx. 83 caracteres) |
| `expediente` | `VARCHAR(60)` | Sí | Número de expediente del órgano |
| `titulo` | `TEXT` | Sí | Hasta 1.427 caracteres |
| `enlace` | `VARCHAR(255)` | Sí | Enlace público |
| `organo_id` | `VARCHAR(20)` FK → `organo` | No | Órgano de la versión de rasgos (10 expedientes cambian de órgano entre versiones) |
| `procedimiento` | `VARCHAR(4)` FK → `cat_procedimiento` | Sí | |
| `tipo_contrato` | `VARCHAR(4)` FK → `cat_tipo_contrato` | Sí | |
| `subtipo_contrato` | `VARCHAR(4)` | Sí | |
| `cpv_principal` | `CHAR(8)` FK → `cpv` | Sí | |
| `importe_sin_iva`, `importe_con_iva`, `valor_estimado` | `NUMERIC(18,4)` | Sí | Máximo observado: 2.646 M€. Hoy ningún importe trae más de dos decimales; los cuatro de margen evitan redondear sin avisar si un mes nuevo los trae |
| `importe_atipico` | `BOOLEAN` | No | Por encima del p99,9 (L3) |
| `nuts` | `VARCHAR(5)` | Sí | |
| `lugar` | `VARCHAR(60)` | Sí | |
| `duracion` | `NUMERIC(8,2)` | Sí | |
| `duracion_unidad` | `VARCHAR(3)` | Sí | MON, ANN, DAY |
| `urgencia`, `sistema_contratacion` | `VARCHAR(2)` | Sí | |
| `n_lotes` | `SMALLINT`, `CHECK (>= 0)` | Sí | 0 si no está dividido en lotes (máx. 157) |
| `fin_presentacion` | `TIMESTAMP` | Sí | Fin del plazo de ofertas, en hora local como viene en el XML |
| `fecha_rasgos` | `TIMESTAMPTZ` | No | `updated` de la versión de rasgos (UTC) |
| `origen_rasgos` | `VARCHAR(15)` | No | `en_plazo` o `primera_version` |
| `ultimo_estado` | `VARCHAR(4)` FK → `cat_estado` | No | Estado de la última versión de la ventana. **No es un rasgo:** sirve para saber si sigue abierta |
| `ultimo_fin_presentacion` | `TIMESTAMP` | Sí | Fin de plazo de la última versión. El órgano puede ampliar el plazo después de publicar, así que es el que decide si sigue abierta (con el plazo de la versión de rasgos saldrían 388 abiertas en vez de 410). Tampoco es un rasgo |
| `ultima_actualizacion` | `TIMESTAMPTZ` | No | `updated` de la última versión. Tampoco es un rasgo |
| `n_versiones` | `SMALLINT`, `CHECK (> 0)` | No | Versiones del expediente en la ventana |
| `tiene_borrado` | `BOOLEAN` | No | Tiene aviso de borrado en el feed |

### `lote` · una fila por lote con resultado (`atom_id` + `lote_id`)

| Columna | Tipo PostgreSQL | Nulo | Origen y regla |
|---|---|---|---|
| `atom_id` | `VARCHAR(100)` PK, FK → `licitacion` | No | |
| `lote_id` | `VARCHAR(10)` PK | No | Número de lote, o `0` si el expediente no tiene lotes (L8) |
| `resultado` | `VARCHAR(4)` FK → `cat_resultado` | No | Resultado final (ver regla abajo) |
| `ofertas` | `SMALLINT`, `CHECK (>= 0)` | Sí | Ofertas recibidas (máx. 205) |
| `fecha_adjudicacion` | `DATE` | Sí | |
| `importe_adjudicacion_sin_iva` | `NUMERIC(18,4)` | Sí | |
| `n_resultados` | `SMALLINT`, `CHECK (> 0)` | No | Filas de resultado agrupadas: más de 1 en acuerdos marco con varios adjudicatarios |
| `fecha_resultado` | `TIMESTAMPTZ` | No | `updated` de la versión de la que sale el resultado |

**Regla del resultado final.** Para cada lote se toma la **versión más reciente que trae resultado de ese lote**. Si esa versión trae varias filas del mismo lote (acuerdos marco con varios adjudicatarios), se queda la de menor `orden_resultado` y `n_resultados` guarda cuántas había. Dentro de un mismo lote y versión las ofertas y la fecha de adjudicación nunca cambian. El resultado sí puede variar entre filas: pasa en 67 lotes de gold, y en 66 es 8/9 (adjudicado o formalizado), que para la variable objetivo significan lo mismo. El otro trae 8 con 1 oferta y 4 (desistimiento) en una fila secundaria; se queda el 8.

### `cpv` y `licitacion_cpv` · relación N:M

| Tabla | Columna | Tipo PostgreSQL | Nulo | Regla |
|---|---|---|---|---|
| `cpv` | `cpv` | `CHAR(8)` PK | No | 2.185 códigos distintos en gold |
| `cpv` | `division` | `CHAR(2)` | No | Dos primeros dígitos |
| `licitacion_cpv` | `atom_id` | `VARCHAR(100)` PK, FK | No | |
| `licitacion_cpv` | `cpv` | `CHAR(8)` PK, FK | No | Cada CPV de `cpvs` de la versión de rasgos (42.631 filas) |
| `licitacion_cpv` | `es_principal` | `BOOLEAN` | No | Coincide con `cpv_principal` |

La tabla `cpv` solo guarda el código y la división. Las descripciones oficiales no vienen en los ZIP; si hacen falta, se añaden más adelante desde el vocabulario CPV.

### Catálogos

`cat_procedimiento`, `cat_tipo_contrato`, `cat_estado` y `cat_resultado` se cargan desde `src/radar/codigos.py` (listas 2.07, 2.08, 2.04 y 2.09). `cat_procedimiento.es_negociado` marca los negociados, que se tratan aparte. `cat_resultado.categoria` vale `desierto` (3), `adjudicado` (8, 9) u `otro` (desistimiento, renuncia…), y la variable objetivo solo usa las dos primeras.

## Relaciones y cómo evitar multiplicar o perder filas

| Relación | Cardinalidad | Riesgo en un JOIN | Cómo se evita |
|---|---|---|---|
| `organo` → `licitacion` | 1:N | Ninguno si se une por `organo_id` | `organo_id` es PK |
| `licitacion` → `lote` | 1:N (0..N) | Un `INNER JOIN` pierde las licitaciones sin resultado (1.731 en plazo sin ningún lote) | `LEFT JOIN` cuando interesan las pendientes; control de recuento |
| `licitacion` ↔ `cpv` | N:M | Unir `lote` con `licitacion_cpv` multiplica cada lote por su número de CPV (de media, 2,2 por licitación) | Para rasgos se usa `cpv_principal`; para filtrar por CPV, `EXISTS` en lugar de `JOIN` |
| `lote` ↔ resultados de silver | 1:N en acuerdos marco | Contar filas de resultado en vez de lotes (era el sesgo de la Actividad 1) | Gold ya tiene una fila por lote |
| Catálogos | 1:N | Un código fuera de la lista desaparecería con `INNER JOIN` | FK obligatoria: un código desconocido hace fallar la carga |

## Reglas abiertas resueltas

- **Versiones sin ID_PLATAFORMA (95, todas de 2021-09).** L7 recupera 76 por el nombre exacto del órgano. Las 19 restantes no tienen órgano y gold las excluye: son 18 licitaciones y 13 lotes, todos de 2021. Lo comprueba un control en `04_validar_gold.sql`.
- **Lotes sin resultado dentro de la ventana.** Si una licitación no tiene resultado al final de la ventana (31/10/2026), **no tiene filas en `lote`**: está pendiente, no es negativa ni positiva. No entra en el entrenamiento y aparece en `v_radar_abiertos` si sigue en plazo. Son 1.731 licitaciones con versión en plazo y sin resultado, sobre todo las publicadas en los últimos meses (censura temporal).
- **Resultados que no cierran el lote** (desistimiento 257, renuncia 66). Se guardan en `lote`, pero las vistas del objetivo los excluyen porque el lote no llegó a competir.
- **Columnas constantes fuera de gold.** En los 13 meses, `moneda` es siempre `EUR` y `adjudicado_sin_ofertas` siempre falso. No pasan a gold, y un control en `04_validar_gold.sql` comprueba sobre el esquema `silver` que siguen constantes. Si un mes nuevo trae otro valor, el control falla y se revisa el modelo.
- **Fuera de gold por diseño:** los adjudicatarios, que no se extraen nunca, y las columnas técnicas (`archivo`, `n_version`, marcas de versión). La trazabilidad queda en `silver.versiones`.

## Vistas (#25)

La variable objetivo se define una sola vez, en `v_lotes_cerrados`, y las otras vistas la reutilizan. Así, si cambia la definición de baja concurrencia, se cambia en un único sitio.

| Vista | Granularidad | Qué devuelve |
|---|---|---|
| `v_lotes_cerrados` | Lote cerrado (desierto o adjudicado) de cualquier licitación | `baja_concurrencia` (desierto o 0-1 ofertas), órgano, procedimiento y fecha de adjudicación. Base de las demás vistas. Excluye el único adjudicado sin número de ofertas, que no se puede etiquetar. 19.336 lotes |
| `v_lotes_modelo` | Lote cerrado (desierto o adjudicado) de una licitación con `origen_rasgos = 'en_plazo'` | Rasgos de la versión en plazo + `baja_concurrencia` (desierto o 0-1 ofertas) + `es_negociado`. **El resultado final solo aporta el objetivo**, nunca rasgos. `tipo_organo` sale de `organo` (versión más reciente); es un dato estable del órgano y solo cambia en 26 órganos, así que no adelanta el resultado. 6.522 lotes, 6.201 de procedimientos abiertos (1 y 9), con un 42,8 % de baja concurrencia en abiertos |
| `v_tasa_organo_mes` | Órgano y mes de adjudicación | Lotes cerrados y lotes con baja concurrencia. Para usarla sin fuga, la tasa de un lote se calcula solo con los meses **anteriores** a su `fecha_rasgos` |
| `v_radar_abiertos` | Licitación cuyo último estado es `PUB` y cuyo `ultimo_fin_presentacion` es posterior a la fecha de corte (última actualización de la ventana, pasada a hora de Madrid) | Rasgos + tasa histórica de su órgano y de su procedimiento (vacía si el órgano no tiene lotes cerrados: 37 casos). Es la vista que usaría el producto (410 licitaciones a 31/10/2026) |

### Recuento de filas en los JOIN (16/12)

Comprobado sobre la base cargada con la silver de 13 meses:

| JOIN | Antes | Después | Lectura |
|---|---|---|---|
| `lote` ⋈ `licitacion` | 19.660 lotes | 19.660 | No se pierde ni se multiplica ninguno (FK obligatoria) |
| `lote` ⋈ `cat_resultado`, solo desierto o adjudicado | 19.660 | 19.336 (`v_lotes_cerrados`) | Salen los 323 lotes con resultado `otro` (desistimiento, renuncia…), que es lo buscado, y 1 adjudicado sin número de ofertas |
| `v_lotes_cerrados` ⋈ `licitacion` con `origen_rasgos = 'en_plazo'` | 19.336 | 6.522 (`v_lotes_modelo`) | Solo quedan lotes con rasgos sin fuga; `cat_procedimiento` va con `LEFT JOIN` para no perder lotes sin procedimiento |
| `lote` ⋈ `licitacion_cpv` | 19.660 | 47.796 | Multiplica cada lote por sus CPV: por eso ninguna vista hace este JOIN |
| `licitacion` ⟕ `lote`, en plazo y sin lote | 7.457 en plazo | 1.731 sin lote | Pendientes: no entran al modelo |
| `v_tasa_organo_mes` (suma de `lotes_cerrados`) | 19.336 | 19.336 | La agregación no pierde lotes |
| `licitacion` ⟕ tasas en `v_radar_abiertos` | 410 | 410 | `LEFT JOIN`: los 37 órganos sin historial quedan con tasa vacía |

Los scripts 02 y 03 se pueden repetir: al ejecutarlos dos veces los recuentos no cambian.

## Controles previstos (#26)

Unicidad de cada PK, nulos en columnas `NOT NULL`, FK sin correspondencia, filas antes y después de cada JOIN de las vistas y reconciliación de recuentos con la silver:

| Control | Esperado |
|---|---|
| `organo` | 2.616 filas |
| `licitacion` | 19.179 filas: 19.197 expedientes menos 18 sin órgano |
| `lote` | 19.660 filas: 19.673 lotes menos 13 de licitaciones sin órgano |
| `licitacion_cpv` | 42.631 filas, ninguna duplicada |
| `v_lotes_modelo` | 6.522 filas |
| `moneda` y `adjudicado_sin_ofertas` en silver | Un solo valor distinto |
