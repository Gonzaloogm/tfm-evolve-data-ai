# Bitácora del proyecto

Registro de lo que se va haciendo, quién lo hace y dónde está. Sirve para ubicarnos rápido y para tener a mano las evidencias de cada actividad. Se actualiza al cerrar tareas del [tablero](https://github.com/users/Gonzaloogm/projects/2). Los motivos de los cambios de rumbo están en [`decisiones.md`](decisiones.md).

## Actividad 0 · Equipo, ideas y repositorio

| Fecha | Qué | Quién | Evidencia |
|---|---|---|---|
| 22/10/2026 | Creación del repositorio y README inicial | Gonzalo | `993b0a2`, `dc2986c` |
| 24/10 - 06/11/2026 | Redacción de las fichas de ideas, `.gitignore` y versiones de `00_ideas.md` | Gonzalo | `c7fca57` … `e162959` |
| 08/11/2026 | Revisión de `00_ideas.md` | Vanessa | `e2640d9` |
| 09/11/2026 | Ajuste de las ideas al feedback del profesorado | Gonzalo | `bb14460`, `3222889` |

## Comprobación de fuentes (entre la Actividad 0 y la 1)

| Fecha | Qué | Quién | Evidencia |
|---|---|---|---|
| 09/11/2026 | Inspección de `calendar` y `listings` de Inside Airbnb (RevPAR Pulse) | Gonzalo | #9, `21595af` |
| 09/11/2026 | Repetición de la simulación de Cuándo Enchufo con plazos iguales | Gonzalo | #10 |
| 09/11/2026 | Descarga de un mes de PLACSP y primer parseo del XML | Ricardo | #1 |
| 09/11/2026 | Prueba preliminar de concurrencia en licitaciones TI (feed Atom) | Gonzalo | `ab4299e` |
| 10/11/2026 | Token de ESIOS para Cuándo Enchufo | Vanessa | #11 |
| 11/11/2026 | Análisis de los ficheros mensuales de PLACSP (S2, S3 y script) | Ricardo | PR #15, `3471a7c` |
| 11/11/2026 | Integración del análisis en el repositorio y concurrencia TI | Gonzalo | `a2ee514` |
| 12/11/2026 | Notebook de tendencia 2025-2026 y cambios en S2 y S3 | Ricardo | `2a24f65`, `c0e413b` |
| 15/11/2026 | Recordatorio a Brainy Commerce y elección de la idea final | Gonzalo | #12, #13 |

## Actividad 1 · Python: fuentes, EDA y limpieza

| Fecha | Qué | Quién | Evidencia |
|---|---|---|---|
| 15/11/2026 | Parser de PLACSP (`src/radar/`), EDA, limpieza, validaciones y capa silver | Gonzalo | `91bccfe` |
| 15/11/2026 | Ficha de la entrega, diccionario de silver y muestras | Gonzalo | `91bccfe` |
| 17/11/2026 | Notebook ejecutado con salidas, sesgos de la muestra y versiones fijadas | Gonzalo | `ed62b5e`, `fd7e28b` |
| 25/11/2026 | Petición de contactos a empleabilidad (respuesta: buscar por LinkedIn) | Gonzalo | #14 |
| 30/11/2026 | Script de descarga de PLACSP con SHA-256 | Gonzalo | #19, `fe2f0d4` |
| 30/11/2026 | Bitácora del proyecto | Gonzalo | `33670b4` |
| 01/12/2026 | Revisión de las etiquetas de los códigos: intercambio de los tipos 31/32 y etiquetas de resultado, README y ficha | Vanessa | #16, `675d31c` … `af62fa2` |
| 01/12/2026 | Comprobación en los XML de la versión de lista que cita cada código (estado 2.04, procedimiento 2.07, tipo 2.08, resultado 2.09) | Gonzalo | #16 |
| 02/12/2026 | Reapertura de #16 con tres puntos pendientes: PUB/EV, mención a #2 en la ficha y reejecutar el notebook | Gonzalo | #16 |
| 04/12/2026 | Etiquetas de PUB y EV según la lista 2.04 | Vanessa | `82180fc` |
| 05/12/2026 | Revisión de #1-#4 en las issues | Ricardo | #1-#4 |
| 05/12/2026 | Cierre de #2-#4: desglose del 43,6 %, enlace desierta-relicitación, campos disponibles en plazo y condiciones de reutilización | Gonzalo | `cf9ced0`, `159175d` |
| 05-06/12/2026 | Revisión cruzada: cifras de la ficha contra el notebook, nulos en bruto, nota de los procedimientos minoritarios, quitar la mención a #2 y ejecución desde cero siguiendo el README | Vanessa | #17, `71cb317` … `c703a03` |
| 06/12/2026 | Base de la tabla de concurrencia (última versión, antes de la limpieza) y redondeo de los nulos | Gonzalo | `23053b8` |
| 06/12/2026 | Etiquetas de procedimiento 7 y 12, y retirada de los códigos que no están en las listas citadas; notebook reejecutado (salidas y muestras sin cambios) | Gonzalo | #16 |
| 06/12/2026 | Variable objetivo, clase minoritaria y baseline (notebook, 2.8) | Gonzalo | #6 |
| 06/12/2026 | Lecturas de los gráficos de 2.3 a 2.7 y celda que respalda las cifras de la ficha calculadas sobre la silver | Gonzalo | #17 |
| 06/12/2026 | Entrega en Classroom | Todos | #18 |

### Reparto de tareas de la Actividad 1

Plazos fijados por cada responsable en el chat del equipo el 30/11. El 04/12 se envió un recordatorio con fecha límite el 05/12 a las 12:00.

| Tarea | Responsable | Asignada | Plazo | Cómo se cerró |
|---|---|---|---|---|
| Descargar y parsear un mes de PLACSP (#1) | Ricardo | 09/11 | — | Ricardo, 09/11 |
| Concurrencia, versión en plazo y condiciones de reutilización (#2-#4) | Ricardo | 09/11 | 01/12 | Revisión de Ricardo el 05/12; completadas y cerradas por Gonzalo el 05/12 |
| Etiquetas de los códigos (#16) | Vanessa | 25/11 | 01/12 | Vanessa corrigió 31/32, resultados y PUB/EV; Gonzalo, procedimientos 7 y 12 y códigos sobrantes el 06/12 |
| Revisión cruzada (#17) | Vanessa | 25/11 | 03/12 | Vanessa revisó cifras y ejecución el 06/12; Gonzalo añadió las lecturas y la celda de cifras |
| Variable objetivo (#6) | Vanessa | 09/11 | 01/12 | Gonzalo, 06/12 |
| Entrega en Classroom (#18) | Gonzalo | 25/11 | 06/12 | 06/12 |

### Pendiente a 06/12/2026

| Tarea | Responsable | Estado |
|---|---|---|
| Entrevista con una consultora TI (#5) | Todos | En espera |

## Actividad 2 · SQL y capa gold

| Fecha | Qué | Quién | Evidencia |
|---|---|---|---|
| 08/12/2026 | Identificadores del órgano por separado y decisión de la clave del órgano y de la granularidad por lote | Gonzalo | `4138d8c`, `fef7187` |
| 08/12/2026 | Tablero de la Actividad 2 (#20-#31) con responsables y fechas | Gonzalo | [tablero](https://github.com/users/Gonzaloogm/projects/2) |
| 10/12/2026 | Descarga de los 11 meses que faltaban (2025-10 a 2026-08), con integridad y SHA-256 comprobados | Gonzalo | #20 |
| 15/12/2026 | Pipeline de varios meses (`limpieza.py`, `pipeline.py`), equivalencia con la silver de la Actividad 1 y silver de 13 meses | Gonzalo | #21 |
| 15/12/2026 | Borrador del modelo de datos de gold y diagrama (`docs/modelo_datos.md`) | Gonzalo | #23 |
| 15/12/2026 | Prueba de ejecución desde un clon limpio: notebook de la Actividad 1 reejecutado desde los ZIP con el parser actual (mismas cifras; 3 columnas de órgano más en la extracción y en la muestra) y tabla de los 13 ZIP con su SHA-256 | Gonzalo | #20, #21 |
| 15/12/2026 | Cambio del motor de gold a PostgreSQL en Docker, con esquemas `silver` y `gold` | Gonzalo | #23, #24 |
| 16/12/2026 | PostgreSQL en Docker (`docker-compose.yml`, `.env.example`), `sql/01_crear_tablas.sql` con los esquemas `silver` y `gold`, y carga desde silver (`src/radar/base_datos.py`). Comprobado: carga repetible y las 59 columnas cuadran con el parquet | Gonzalo | #24 |
| 16/12/2026 | Generación de gold y vistas (`sql/02_generar_gold.sql`, `sql/03_vistas.sql`). Recuentos iguales a los previstos en el modelo (2.616 órganos, 19.179 licitaciones, 19.660 lotes, 42.631 filas de `licitacion_cpv`, 6.522 lotes en `v_lotes_modelo`, 410 en `v_radar_abiertos`), JOIN contados y scripts repetibles | Gonzalo | #25 |
| 16/12/2026 | Revisión final del modelo contra la base cargada: tipos y cifras recomprobados, corregidos tres tipos, el diagrama y dos cifras del texto. Modelo marcado como final | Gonzalo | #23 |
| 17/12/2026 | Desempate explícito al elegir los datos de cada órgano en `sql/02_generar_gold.sql` (cifras de gold sin cambios) | Gonzalo | #25 |
| 18/12/2026 | #22 reasignada a Gonzalo: sin avance en la fecha acordada (17/12) | Gonzalo | #22 |
| 18/12/2026 | `docs/proyecto.md`: problema y usuario, MVP con procedimientos abiertos, cambios desde la Actividad 0, fuera del alcance y limitaciones, con cifras de gold | Gonzalo | #22 |
| 18/12/2026 | Revisión general desde un clon limpio. `v_lotes_cerrados` excluye el único adjudicado sin número de ofertas, que entraba en las tasas históricas como «no baja» (19.336 lotes; `v_lotes_modelo` y `v_radar_abiertos` sin cambios) | Gonzalo | #25 |
| 18/12/2026 | Contrato de datos de gold (`docs/contrato_datos.md`) con nulos medidos y condiciones de uso, cifras de concurrencia de la Actividad 1 recalculadas por lote y entrega `docs/entregas/02_sql.md` | Gonzalo | #29 |
| 22/12/2026 | #26, #27 y #28 reasignadas a Gonzalo: sin avance en la fecha acordada (21/12) | Gonzalo | #26, #27, #28 |
| 22/12/2026 | Controles de calidad de gold (`sql/04_validar_gold.sql`): 30 controles con resultado esperado y obtenido, todos cuadran, y comprobado que detectan errores introducidos a propósito | Gonzalo | #26 |
| 22/12/2026 | Consultas de uso con resultado esperado y obtenido (`sql/05_consultas_uso.sql`), comprobación de si el radar habría ayudado, con dos formas alternativas de calcular la tasa, y muestra de gold en CSV. Anotadas tres limitaciones: la tasa del órgano mezcla procedimientos, usa la fecha de adjudicación y el alcance incluye CPV secundarios | Gonzalo | #27 |
| 22/12/2026 | `data/README.md`: dónde está la base, tablas de gold y cómo recrearlas. Índice del README actualizado. Queda pendiente la prueba en otro equipo | Gonzalo | #28 |
| 22/12/2026 | Revisión de la entrega contra el enunciado: añadido qué información falta, nota en la ficha de la Actividad 1 con las tasas recalculadas y `docs/proyecto.md` al día. Base regenerada, con los mismos recuentos y los 30 controles correctos | Gonzalo | #30 |
| 22/12/2026 | Reconstrucción completa desde un clon limpio de GitHub, con un entorno nuevo y una base aparte: mismos recuentos, controles, consultas y muestras. Corregido el primer arranque: la carga fallaba si se lanzaba antes de que PostgreSQL estuviera listo (`docker compose up -d --wait`) | Gonzalo | #28, #30 |
