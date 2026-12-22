# Radar de Oportunidades

**Equipo:** Gonzalo Gardón Martín, Vanessa Carnero Olivares, Ricardo Jiménez Fosado · **Estado:** idea definitiva, actualizada en la Actividad 2 (22/12/2026)

Radar de Oportunidades señala a los equipos comerciales de consultoras TI qué licitaciones públicas abiertas tienen más riesgo de quedarse con poca o ninguna competencia, a partir de los datos abiertos de la Plataforma de Contratación del Sector Público (PLACSP).

## Problema y usuario

**Usuario:** comercial o preventa de una consultora tecnológica o integrador de sistemas (pyme o mediana) que vende a la Administración.

**Problema:** cada semana tiene que decidir a qué licitaciones TI presentarse, con tiempo limitado para preparar ofertas. Hoy revisa a mano perfiles del contratante y sedes electrónicas, y no tiene una forma de saber de antemano en cuáles competirá con pocas empresas. Presentarse donde hay poca competencia aumenta la probabilidad de ganar con el mismo esfuerzo.

**Lo que sabemos de los datos (Actividades 1 y 2):** la baja concurrencia es frecuente y varía con el procedimiento y el órgano, así que hay algo que predecir. En los 6.201 lotes TI de procedimientos abiertos con resultado conocido de octubre de 2025 a octubre de 2026, el 42,8 % quedó desierto o recibió 0 o 1 ofertas. En los negociados sin publicidad es el 93,5 %, porque la baja concurrencia viene del propio procedimiento.

**¿Habría ayudado el radar?** Algo, pero no lo suficiente por sí solo. En los lotes abiertos publicados de marzo a mayo de 2026, los de órganos con una tasa histórica alta acabaron con baja concurrencia en el 46,7 % de los casos, frente al 35,8 % de los de tasa baja. Además, el 40 % no tenía historial suficiente de su órgano. La tasa del órgano sirve de punto de partida y el modelo tiene que mejorarla ([`02_sql.md`](entregas/02_sql.md#consultas-de-uso)).

**Hipótesis pendiente de validar:** que esta información cambia a qué licitaciones se presenta un comercial. Se contrastará con al menos una entrevista a un responsable comercial de una consultora TI (issue #5).

## Cómo lo usa

Cada semana, el comercial abre el radar y ve dos cosas distintas, que no se mezclan:

1. **Licitaciones abiertas (estimación).** Las licitaciones TI en plazo, ordenadas por riesgo estimado de baja concurrencia, con su explicación: por ejemplo, el procedimiento y la tasa histórica del órgano. Es una predicción y se presenta como tal.
2. **Histórico de órganos (dato observado).** Qué órganos repiten licitaciones TI desiertas o con una sola oferta. Sirve para decidir a qué órganos acercarse, aunque hoy no tengan nada abierto.

Filtra por órgano, comunidad, importe y CPV, y decide a cuáles presentarse.

## MVP

**Radar de licitaciones TI abiertas con baja concurrencia esperada, empezando por los procedimientos abiertos** (abierto y abierto simplificado), como indicó el feedback de la Actividad 1. En los negociados la baja concurrencia es casi segura por el tipo de procedimiento, así que no aporta información y se tratan aparte.

| Pieza | Qué incluye | Estado (22/12/2026) |
|---|---|---|
| Datos | 13 meses de PLACSP (octubre de 2025 a octubre de 2026), licitaciones con CPV 72 o 48, en capas raw, silver y gold | Hecho: pipeline y base PostgreSQL ([`modelo_datos.md`](modelo_datos.md)) |
| Variable objetivo | Baja concurrencia: lote desierto o adjudicado con 0 o 1 ofertas | Definida en la vista `v_lotes_cerrados` |
| Conjunto de entrenamiento | Rasgos de la primera versión en plazo de cada licitación y resultado final de cada lote, sin información posterior al plazo | Hecho: `v_lotes_modelo`, 6.522 lotes (6.201 en procedimientos abiertos) |
| Radar | Licitaciones publicadas con el plazo abierto, con la tasa histórica de su órgano y de su procedimiento | Hecho en SQL: `v_radar_abiertos`, 410 licitaciones a 31/10/2026 (372 en procedimientos abiertos) |
| Modelo | Baseline (tasa histórica por procedimiento y órgano) y modelos interpretables, validados en el tiempo | Siguientes actividades |
| Producto | Panel con el ranking, filtros y la explicación de cada puntuación; asistente que explica la puntuación citando los datos | Siguientes actividades |

**Criterio de éxito:** que el modelo ordene mejor que el baseline las licitaciones que acabaron con baja concurrencia, evaluado como si se hubiera usado en el momento de decidir, y que un comercial lo use para elegir licitaciones en una prueba breve.

## Qué ha cambiado desde la Actividad 0 y por qué

El detalle y la fecha de cada cambio están en [`decisiones.md`](decisiones.md).

| En la Actividad 0 | Ahora | Por qué |
|---|---|---|
| Una de cinco ideas candidatas | Idea definitiva | Es la única con datos públicos reales que no depende de una colaboración externa (15/11) |
| CPV 72, valorando el 48 | CPV 72 y 48 | Es el segmento TI del producto: servicios informáticos (72) y paquetes de software (48) (15/11) |
| Objetivo «desierta o una sola oferta», por confirmar | Baja concurrencia: desierto o 0-1 ofertas | Solo queda desierto un 3-4 % de los lotes TI, demasiado poco para entrenar (15/11 y 06/12) |
| Todos los procedimientos | Primero los procedimientos abiertos; negociados aparte | Feedback de la Actividad 1: en los negociados la baja concurrencia viene del procedimiento (18/12) |
| Gold con una fila por licitación | Gold con una fila por lote | Un acuerdo marco con varios adjudicatarios tiene varios resultados en el mismo lote; contar resultados en vez de lotes daba una tasa equivocada (08/12) |
| Periodo acotado del feed | 13 meses de ficheros mensuales | Con dos meses solo 97 expedientes tenían a la vez versión en plazo y resultado; con 13 meses son 6.522 lotes (15/12) |
| Posible enlace entre una desierta y su relicitación | Descartado | El feed no trae referencias a la licitación anterior y emparejar por título confunde contratos periódicos ([`01_python.md`](entregas/01_python.md), sección 4) |
| Motor SQL sin decidir | PostgreSQL 15 en Docker, un esquema por capa | Es el entorno del curso y la base se reconstruye igual en cualquier equipo (15/12) |

## Fuera del alcance

- **Otras fuentes:** licitaciones europeas (TED), plataformas autonómicas que no se agregan en la sindicación de PLACSP y contratos menores.
- **Pliegos:** lectura de los PDF técnicos con OCR o NLP.
- **Relicitaciones:** enlazar una licitación desierta con su nueva convocatoria.
- **Adjudicatarios:** no se extraen ni se guardan; pueden ser personas físicas y el producto no los necesita.
- **Funciones comerciales:** alertas automáticas, exportación de leads e integración con CRM.
- **Causas:** el radar muestra asociaciones; no afirma por qué una licitación queda con poca competencia.

## Limitaciones conocidas

- **Censura temporal.** Solo se pueden etiquetar los lotes ya resueltos, y los que acaban con baja concurrencia se resuelven antes (mediana de 30 días tras el fin del plazo, frente a 47). En los procedimientos abiertos publicados en los últimos meses de la ventana, la tasa de baja concurrencia sale más alta (48,8 % desde junio de 2026, frente a 41,3 % hasta mayo) porque todavía faltan las que tardan más. Se tendrá en cuenta al entrenar y evaluar.
- **Cobertura geográfica parcial.** Algunas comunidades publican en sus propias plataformas: por lugar de ejecución, Cataluña reúne el 1,8 % de las licitaciones de gold y el País Vasco el 0,5 %, frente al 37,2 % de Madrid. El producto debe avisarlo.
- **Tasa del órgano inflada.** Cuenta todos los procedimientos, también los negociados. Se propone separarla por procedimiento ([`02_sql.md`](entregas/02_sql.md#9-limitaciones), limitaciones).
- **Alcance por CPV.** Entran licitaciones con un CPV 72 o 48 secundario cuyo objeto principal no es TI. Hay que decidir si el producto las muestra.
- **Validación con usuarios pendiente.** La utilidad para el comercial es todavía una hipótesis (#5).

## Documentos relacionados

- Ideas iniciales: [`entregas/00_ideas.md`](entregas/00_ideas.md) (idea 3)
- Actividad 1, fuente y EDA: [`entregas/01_python.md`](entregas/01_python.md)
- Modelo de datos de gold: [`modelo_datos.md`](modelo_datos.md)
- Decisiones: [`decisiones.md`](decisiones.md) · Bitácora: [`bitacora.md`](bitacora.md)
