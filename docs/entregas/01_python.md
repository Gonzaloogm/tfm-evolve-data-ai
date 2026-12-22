# Actividad 1 · Python: fuentes de datos, EDA y limpieza

**Proyecto:** Radar de Oportunidades · **Equipo:** Gonzalo Gardón Martín, Vanessa Carnero Olivares, Ricardo Jiménez Fosado · **Fecha:** 15/11/2026

**Evidencias:** notebook [`notebooks/01_python.ipynb`](../../notebooks/01_python.ipynb) · parser [`src/radar/placsp.py`](../../src/radar/placsp.py) · códigos [`src/radar/codigos.py`](../../src/radar/codigos.py) · datos y diccionario de silver [`data/README.md`](../../data/README.md) · muestras [`data/muestras/`](../../data/muestras/) · decisiones [`docs/decisiones.md`](../decisiones.md) · análisis exploratorio previo de los ficheros mensuales [`radar-oportunidades/`](../../radar-oportunidades/README.md)

**Pipeline de la entrega:** el notebook más `src/radar/`. El script de `radar-oportunidades/` es la exploración que se hizo antes de elegir la idea; se conserva como antecedente, pero no forma parte de este pipeline ni genera la silver.

## 1. Idea candidata

**Radar de Oportunidades** es la idea definitiva del proyecto (ver [`docs/decisiones.md`](../decisiones.md)). CartRescue Marketplace dependía de que Brainy Commerce cediera datos y un revisor, y no hubo respuesta. Radar es la única propuesta con datos públicos reales que no depende de una colaboración externa.

**Problema que abordan los datos en esta actividad:** saber si los datos abiertos de contratación pública permiten identificar qué licitaciones TI reciben **poca competencia** (desiertas o con una sola oferta). Es la base de la pregunta del producto: *"¿a qué licitaciones abiertas merece la pena presentarse porque tendré poca competencia?"*.

## 2. Datos necesarios y para qué

| Información | Variables | Uso en el producto | Estado |
|---|---|---|---|
| Licitaciones TI y sus características | CPV, procedimiento, tipo de contrato, importe, órgano, lugar, duración, plazo, número de lotes | Variables explicativas del modelo y filtros del panel | **Obtenida** |
| Resultado de cada lote | Código de resultado (desierto, adjudicado, formalizado) y número de ofertas recibidas | Variable objetivo: baja concurrencia | **Obtenida** |
| Versión de cada licitación mientras estaba abierta | Estado de cada versión y fecha de publicación | Entrenar sin información posterior (solo lo que se sabía con la licitación abierta) | **Obtenida en parte**: dos meses no cubren la vida completa de todas las licitaciones |
| Histórico más largo | Ficheros mensuales anteriores (desde 2016) | Más casos para entrenar y validar en el tiempo | **Pendiente**: se ampliará en la Actividad 2 o en la 8 |
| Validación con un usuario real | Entrevista con un comercial o preventa de una consultora TI | Comprobar que la salida le ayuda a decidir | **Pendiente** (guía preparada en [S2](../../radar-oportunidades/docs/S2.md), sección H) |

## 3. Ficha de la fuente: PLACSP, sindicación 643

### Origen y acceso
- **Proveedor:** Ministerio de Hacienda, Dirección General del Patrimonio del Estado, a través de la Plataforma de Contratación del Sector Público (PLACSP).
- **Conjunto:** *licitaciones publicadas en los perfiles del contratante ubicados en PLACSP, excluyendo los contratos menores* (sindicación 643). Página oficial: [licitaciones publicadas en PLACSP](https://www.hacienda.gob.es/es-es/gobiernoabierto/datos%20abiertos/paginas/licitaciones_plataforma_contratacion.aspx).
- **Método:** descarga de un ZIP mensual por HTTPS, sin registro ni credenciales. Se puede hacer a mano o con [`src/radar/descargar.py`](../../src/radar/descargar.py), que no repite descargas y anota el SHA-256 y la fecha de cada fichero (ampliación opcional: automatizar la adquisición). Pasos y URL en [`data/README.md`](../../data/README.md).
- **Formato:** ZIP con varios documentos **Atom (XML)**. Cada entrada sigue el estándar **CODICE** ([especificación de sindicación v1.10](https://contrataciondelsectorpublico.gob.es/datosabiertos/especificacion-sindicacion.pdf)).
- **Ficheros usados:** `licitacionesPerfilesContratanteCompleto3_202609.zip` (302.945.644 bytes) y `..._202610.zip` (193.793.721 bytes), con su SHA-256 en `data/README.md`. Descargados el 11/11/2026 y el 15/11/2026.

### Condiciones de uso
- La página del conjunto lo presenta como información pública disponible para su reutilización. Las [condiciones de reutilización de Hacienda](https://www.hacienda.gob.es/es-ES/GobiernoAbierto/Datos%20Abiertos/paginas/Datosabiertos.aspx) fijan la **modalidad básica, sin sujeción a condiciones específicas** (texto literal en la ficha de la idea 3, [`00_ideas.md`](00_ideas.md)).
- Se aplican sus condiciones generales: citar la fuente, no alterar ni desnaturalizar la información, no sugerir respaldo institucional y conservar los metadatos de fecha de actualización y de condiciones de reutilización. También el [aviso legal de Hacienda](https://www.hacienda.gob.es/es-ES/Paginas/AvisoLegal.aspx).
- **Uso previsto, transformación y publicación de muestras:** permitidos con esas condiciones. Por tamaño, en el repositorio solo se publica una muestra de 200 expedientes ya transformados, citando la fuente. Los ZIP originales no se suben.

### Protección y privacidad
- Los órganos de contratación son organismos públicos, y el título, el importe y el resultado de una licitación son información pública.
- Los **adjudicatarios** pueden ser personas físicas (autónomos). **No se extraen**: el parser no lee `WinningParty` y la silver no tiene ningún dato de adjudicatarios.
- Los datos completos solo están en los equipos del equipo; en el repositorio no hay credenciales, porque la fuente no las requiere.

### Frecuencia y cobertura
- **Generación:** continua. Cada cambio de estado de una licitación (publicación, adjudicación, formalización, anulación) crea una nueva versión.
- **Publicación:** el feed Atom se actualiza a diario; los ficheros mensuales se publican al cerrar cada mes. El retraso entre un cambio y su aparición en el fichero mensual es, como máximo, de un mes.
- **Periodo disponible:** licitaciones desde 2016. En esta actividad se usan los ficheros de septiembre y octubre de 2026. El de septiembre incluye versiones anteriores de los expedientes (desde 2021); el de octubre, solo las del mes.
- **Cobertura:** licitaciones de los perfiles del contratante alojados en PLACSP. **Quedan fuera** los contratos menores y las licitaciones de las plataformas autonómicas que no se agregan en esta sindicación, que se publican en otros conjuntos.
- **¿Sirve para el producto?** Sí. El producto trabaja con un ritmo semanal y el feed se actualiza a diario.

### Granularidad y variables
- **Unidad original:** una entrada Atom es una **versión de un expediente**, identificada por `atom_id` + `updated`. El mismo expediente aparece una vez por cada cambio de estado.
- Dentro de cada versión, los **resultados son por lote** (`TenderResult`): un expediente con 3 lotes tiene 3 resultados, cada uno con su código y su número de ofertas.
- **Identificadores:** `atom_id` (URL estable del expediente en el feed), `expediente` (número del órgano, que puede repetirse entre órganos) y `lote`.
- **Unidades:** importes en euros sin IVA (`importe_sin_iva`), con IVA y valor estimado; duración con su unidad (meses, años o días); fechas en ISO 8601 con zona horaria.
- El diccionario completo de la capa silver está en [`data/README.md`](../../data/README.md).

## 4. EDA y diagnóstico de calidad

Volumen leído (CPV 72 o 48): **11.768 versiones** de **4.692 expedientes** y **8.938 resultados de lote**, más 359 avisos de borrado. Todos los gráficos y tablas están en la sección 2 del notebook.

| Aspecto | Hallazgo | Consecuencia |
|---|---|---|
| Duplicados | 0 filas idénticas, pero 2.346 versiones repiten la clave `atom_id` + `updated` (el mismo cambio aparece en varios documentos Atom). En 369 el contenido difiere, casi siempre el `estado` (348) | Deduplicar quedándose con el documento más reciente |
| Cobertura temporal | Versiones desde 2021-09 (el ZIP de septiembre arrastra histórico) hasta 2026-10. La mayoría son de septiembre (6.507) y octubre (4.649) de 2026 | Se conservan todas las versiones con su fecha |
| Estados | En la última versión: 51,3 % resuelta, 17,3 % pendiente de adjudicación, 15,9 % adjudicada, 14,5 % en plazo | Muchos expedientes no tienen su versión en plazo en la muestra |
| Procedimiento | Abierto 44,0 %, abierto simplificado 27,3 %, negociado sin publicidad 12,0 %, restringido 12,0 % | Los negociados se tratan aparte |
| Tipo de contrato | Servicios 59,3 %, suministros 40,2 % | — |
| Importes | Mediana ≈ 96.000 €, p99 ≈ 22,3 M€, máximo 461 M€ (acuerdo marco real). 103 importes ≤ 0 en bruto | Escala logarítmica; los ≤ 0 pasan a nulo y los atípicos solo se marcan |
| Resultados | Formalizado 56,1 %, adjudicado 39,9 %, desierto 3,0 %. 85 lotes desiertos con ofertas > 0 (ofertas rechazadas) y ningún adjudicado con 0 ofertas | "Desierta sí/no" está muy desequilibrada |
| Nulos | Lote vacío en el 50,9 % de los resultados (contratos sin lotes); importe de adjudicación nulo en el 4,1 % de los resultados; ofertas nulas en el 0,9 % de los resultados | Esperado; no se imputa |

**Concurrencia por procedimiento** (lotes TI con resultado; última versión de cada expediente, antes de la limpieza):

| Procedimiento | Lotes | % desiertos | % baja concurrencia | Mediana de ofertas |
|---|---:|---:|---:|---:|
| Abierto | 2.151 | 2,7 | 29,3 | 3 |
| Abierto simplificado | 854 | 6,1 | 43,2 | 2 |
| Negociado sin publicidad | 562 | 3,2 | 95,7 | 1 |
| Restringido | 521 | 6,0 | 43,2 | 2 |
| **Total TI** | **4.275** | | **43,6** | |
| **Total sin negociados** | **3.682** | | **35,4** | |

*Nota*: la tabla recoge los 4 procedimientos principales (4.088 de 4.275 lotes); los otros 187 (normas internas, acuerdo marco, negociado con publicidad, licitación con negociación, concurso de proyectos) solo cuentan en los totales. "Sin negociados" excluye ambos negociados.

*Baja concurrencia* = lote desierto o adjudicado con 0-1 ofertas.

> **Nota del 22/12/2026:** estas tasas cuentan filas de resultado, no lotes. En un acuerdo marco con varios adjudicatarios, el mismo lote se contaba varias veces. Contando cada lote una vez, la baja concurrencia de estos dos meses es del 50,4 % (42,0 % sin negociados; 39,6 % en abierto). El cálculo está en la [Actividad 2, sección 7](02_sql.md#7-ajuste-de-las-cifras-de-la-actividad-1). El texto se conserva como se entregó.

**Desglose del 43,6 %:** de los 4.275 lotes TI con resultado, el 4,0 % quedó desierto y el 39,6 % se adjudicó con una sola oferta (1.694 lotes). Ningún lote se adjudicó con 0 ofertas. Sin negociados, los lotes con una sola oferta bajan al 31,3 %. El 3,0 % de desiertos del EDA no coincide porque se calcula sobre todos los resultados leídos, de todas las versiones, y no solo sobre la última versión de cada expediente.

**Objetivo y baseline** (notebook, 2.8). Se propone **baja concurrencia** como variable objetivo, con los negociados aparte. "Desierto" solo tiene 169 lotes positivos (4,0 %), pocos para entrenar; baja concurrencia tiene 1.863 (43,6 %). Como baseline sin modelo se asigna a cada lote la tasa histórica de su grupo, calculada con los lotes adjudicados antes del 01/09/2026 y evaluada con los de septiembre y octubre:

| Baseline | AUC | AUC sin negociados |
|---|---:|---:|
| Tasa por procedimiento | 0,651 | 0,516 |
| Tasa por órgano (si tiene 5 lotes previos o más; si no, procedimiento) | 0,616 | 0,511 |

El procedimiento ordena algo mejor que el azar (0,5), pero casi todo viene de separar los negociados. La tasa por órgano no ayuda todavía: solo el 28,2 % de los lotes evaluados tiene un órgano con historial suficiente, y cruzar órgano y CPV deja aún menos lotes por grupo. Además, la tasa pasa del 36,3 % en los lotes antiguos al 52,2 % en los recientes (censura temporal). El baseline se recalculará con 12 meses o más; con dos meses solo fija cómo se evaluará el modelo.

**¿Se puede enlazar una desierta con su relicitación?** No de forma fiable con estos datos. El extractor no encontró referencias explícitas a la licitación anterior en los registros candidatos. Buscando por órgano, título y CPV principal salen 164 pares candidatos en septiembre y 1.282 en octubre ([S2](../../radar-oportunidades/docs/S2.md), [S3](../../radar-oportunidades/docs/S3.md)), pero sin validar a mano. Una revisión rápida de ejemplos mostró que la coincidencia también empareja contratos periódicos o parecidos. Por eso el producto se centra en la baja concurrencia y no en las relicitaciones.

## 5. Decisiones de limpieza

Cada paso queda anotado en un registro dentro del notebook (sección 6) con las filas afectadas y el motivo.

| Paso | Qué se hace | Filas afectadas | Por qué |
|---|---|---:|---|
| L1 Duplicados | Por cada `atom_id` + `updated` se conserva la copia del documento Atom más reciente, y sus resultados | 2.346 versiones, 2.005 resultados | El mismo cambio aparece en varios documentos; el más reciente refleja el estado corregido |
| L2 Tipos | Importes y duración a decimal, ofertas y lotes a entero, fechas a fecha UTC | 0 valores no convertibles | Poder calcular y filtrar |
| L3 Valores inválidos | Importe ≤ 0 → nulo y marca `importe_invalido`; importe > p99,9 (95,1 M€) → solo marca `importe_atipico`; ofertas < 0 → nulo | 89 importes anulados, 7 marcados | Un presupuesto ≤ 0 no es válido; los importes altos son contratos reales |
| L4 Etiquetas y CPV | Etiquetas `*_desc` de los códigos, CPV de 8 dígitos, división, marcas `cpv_72`, `cpv_48` y `procedimiento_negociado` | — | Lectura humana y filtros del producto |
| L5 Versiones | Orden de versión, primera y última versión, `es_primera_en_plazo` y `tiene_borrado` | 1.092 expedientes con versión en plazo; 27 con borrado | Entrenar solo con lo que se sabía con la licitación abierta |
| L6 Columnas | Se eliminan columnas técnicas (`documento`) y se une la fecha y hora de fin de plazo | — | Silver más simple |

**Lo que no se hace, a propósito:** no se imputan nulos, no se eliminan importes altos y no se guardan adjudicatarios (privacidad). Los análisis usan siempre el código original.

**Campos disponibles con la licitación abierta.** El feed publica una versión nueva de cada expediente con cada cambio de estado. La versión marcada con `es_primera_en_plazo` es la primera en estado PUB, es decir, lo que se veía mientras se podían presentar ofertas (1.092 expedientes en la muestra). De esa versión se pueden usar como variables del modelo:

| Grupo | Campos | Nulos en la versión en plazo |
|---|---|---|
| Objeto | `cpv_principal`, `cpvs`, `cpv_division`, `cpv_72`, `cpv_48`, `titulo` | 0 % |
| Procedimiento | `procedimiento`, `procedimiento_negociado`, `urgencia`, `sistema_contratacion`, `tipo_contrato`, `subtipo_contrato`, `n_lotes` | 0 % |
| Importe | `importe_sin_iva`, `importe_con_iva`, `valor_estimado` | 1,3 % en `importe_sin_iva` |
| Órgano y lugar | `organo_id`, `tipo_organo`, `nuts`, `lugar` | 0,1 % en `nuts`; 10,4 % en `lugar` |
| Plazos | `duracion`, `duracion_unidad`, `fin_presentacion` | 4,5 % en duración; 0,1 % en `fin_presentacion` |

**No se usan como variables**, porque se conocen después del cierre del plazo:
- toda la tabla de resultados: `resultado`, `ofertas`, `fecha_adjudicacion` e `importe_adjudicacion_sin_iva`, de donde sale solo el objetivo;
- los campos calculados mirando versiones posteriores: `n_version`, `versiones_en_muestra`, `es_ultima_version` y `tiene_borrado`;
- `importe_atipico`, porque su umbral (p99,9) se calcula con toda la muestra, incluidas licitaciones posteriores. Para el modelo habrá que recalcularlo solo con datos de entrenamiento.

## 6. Resultados: antes y después

| Tabla | Filas antes | Filas después | Columnas antes | Columnas después | Expedientes |
|---|---:|---:|---:|---:|---:|
| Versiones | 11.768 | 9.422 | 29 | 42 | 4.692 |
| Resultados | 8.938 | 6.933 | 10 | 11 | 3.156 |

Las 9 validaciones de la silver se cumplen: clave única en ambas tablas, ningún resultado sin versión, todas las versiones son TI, `updated` sin nulos, importes positivos o nulos, ofertas no negativas, una sola última versión por expediente y ninguna columna de adjudicatario.

Salidas: `data/silver/placsp_ti_versiones.parquet`, `data/silver/placsp_ti_resultados.parquet`, `data/silver/placsp_ti_resumen.json` y la muestra en `data/muestras/` (200 expedientes).

## 7. Conclusiones de viabilidad

1. **La fuente sirve para el producto.** Es pública, reutilizable, se actualiza a diario y contiene las características de cada licitación y, por lote, el resultado y el número de ofertas.
2. **La variable objetivo es viable.** La baja concurrencia afecta al 43,6 % de los lotes TI (35,4 % sin negociados), frente al 3 % de desiertos. Varía mucho según el procedimiento (29,3 % en abierto, 95,7 % en negociado sin publicidad), así que hay patrones que modelar. Los negociados se tratarán aparte.
3. **La calidad es buena y la limpieza, acotada.** El problema principal eran las versiones repetidas entre documentos; los nulos son pocos o tienen explicación.
4. **Limitación principal: falta histórico.** Solo 1.092 de 4.692 expedientes tienen su versión en plazo dentro de los dos meses. Para entrenar sin fuga de información hay que ampliar a 12 meses o más y unir la versión en plazo con el resultado final.
5. **Sesgos de la muestra.** Hay dos que limitan cómo se pueden leer las cifras:
   - **Censura temporal.** Los resultados de la muestra corresponden a lotes que se **resolvieron** en septiembre u octubre, no a las licitaciones que se **abrieron** entonces. De los 1.092 expedientes con versión en plazo, solo 97 tienen ya resultado. Y de los 3.156 expedientes con resultado, solo esos mismos 97 tienen su versión en plazo dentro de los dos meses. Si unos procedimientos se resuelven antes que otros, el reparto por procedimiento del 43,6 % puede estar desplazado. Por eso el 43,6 % describe las resoluciones de esos dos meses y no se puede tomar como la tasa de todas las licitaciones TI.
   - **Cobertura geográfica.** Según el lugar de ejecución de la última versión, Madrid (ES30) reúne 1.540 expedientes (32,8 %), en parte probablemente porque ahí están los órganos de la Administración General del Estado. Cataluña (ES51) tiene solo 84 (1,8 %) y el País Vasco (ES21), 34 (0,7 %). Encaja con que algunas comunidades publican en sus propias plataformas, que esta sindicación no recoge. El producto debe avisar de que hay comunidades con cobertura parcial.
6. **Siguientes pasos:** ampliar el histórico (Actividad 2) y validar con un comercial o preventa TI que la salida le ayuda a decidir.

## 8. Cómo reproducir

1. Crear el entorno: `python -m venv .venv`, activarlo e instalar `pip install -r requirements.txt`.
2. Descargar los dos ZIP en `data/raw/placsp/` según [`data/README.md`](../../data/README.md).
3. Ejecutar `notebooks/01_python.ipynb` de principio a fin (o `jupyter nbconvert --to notebook --execute --inplace notebooks/01_python.ipynb`).
4. La capa silver queda en `data/silver/` y la muestra en `data/muestras/`.
