-- 03_vistas.sql · Vistas de gold: variable objetivo, tasas históricas y radar de abiertas
--
-- Las tablas guardan hechos; lo calculado va aquí. La variable objetivo se define una sola
-- vez, en v_lotes_cerrados, y el resto de vistas la reutilizan.
--
-- Baja concurrencia = lote desierto o adjudicado con 0 o 1 ofertas.
-- Solo cuentan los lotes cerrados (desierto o adjudicado): desistimientos y renuncias no
-- llegaron a competir y quedan fuera. También los adjudicados sin número de ofertas,
-- porque no se sabe si tuvieron baja concurrencia.

DROP VIEW IF EXISTS gold.v_radar_abiertos;
DROP VIEW IF EXISTS gold.v_tasa_organo_mes;
DROP VIEW IF EXISTS gold.v_lotes_modelo;
DROP VIEW IF EXISTS gold.v_lotes_cerrados;

-- ---------------------------------------------------------------------------
-- v_lotes_cerrados: un lote cerrado por fila, con la variable objetivo
-- Incluye todas las licitaciones, también las de origen_rasgos = 'primera_version':
-- sirven para las tasas históricas, aunque no para entrenar.
-- ---------------------------------------------------------------------------
CREATE VIEW gold.v_lotes_cerrados AS
SELECT l.atom_id,
       l.lote_id,
       li.organo_id,
       li.procedimiento,
       l.resultado,
       cr.categoria,
       l.ofertas,
       l.fecha_adjudicacion,
       (cr.categoria = 'desierto' OR l.ofertas <= 1) AS baja_concurrencia
FROM gold.lote l
JOIN gold.licitacion li   ON li.atom_id = l.atom_id      -- FK obligatoria: no pierde lotes
JOIN gold.cat_resultado cr ON cr.codigo = l.resultado    -- FK obligatoria: no pierde lotes
WHERE cr.categoria IN ('desierto', 'adjudicado')
  -- Un adjudicado sin número de ofertas no se puede etiquetar: queda fuera (1 lote)
  AND (cr.categoria = 'desierto' OR l.ofertas IS NOT NULL);

-- ---------------------------------------------------------------------------
-- v_lotes_modelo: conjunto de entrenamiento
-- Rasgos de la primera versión en plazo; del resultado final solo sale el objetivo.
-- ---------------------------------------------------------------------------
CREATE VIEW gold.v_lotes_modelo AS
SELECT c.atom_id,
       c.lote_id,
       -- Rasgos (lo que se sabía mientras la licitación estaba en plazo)
       li.organo_id,
       o.tipo_organo,      -- dato estable del órgano (versión más reciente), no adelanta el resultado
       li.procedimiento,
       cp.es_negociado,
       li.tipo_contrato,
       li.subtipo_contrato,
       li.cpv_principal,
       LEFT(li.cpv_principal, 2) AS cpv_division,
       li.importe_sin_iva,
       li.valor_estimado,
       li.importe_atipico,
       li.nuts,
       li.duracion,
       li.duracion_unidad,
       li.urgencia,
       li.sistema_contratacion,
       li.n_lotes,
       li.fin_presentacion,
       li.fecha_rasgos,
       -- Objetivo (sale del resultado final; ofertas no se puede usar como rasgo)
       c.resultado,
       c.ofertas,
       c.fecha_adjudicacion,
       c.baja_concurrencia
FROM gold.v_lotes_cerrados c
JOIN gold.licitacion li ON li.atom_id = c.atom_id
JOIN gold.organo o      ON o.organo_id = li.organo_id
-- LEFT JOIN: el procedimiento puede venir vacío y no se quiere perder el lote
LEFT JOIN gold.cat_procedimiento cp ON cp.codigo = li.procedimiento
WHERE li.origen_rasgos = 'en_plazo';

-- ---------------------------------------------------------------------------
-- v_tasa_organo_mes: lotes cerrados y con baja concurrencia por órgano y mes de adjudicación
-- Para usarla sin fuga, la tasa de un lote se calcula solo con los meses anteriores
-- a su fecha_rasgos.
-- ---------------------------------------------------------------------------
CREATE VIEW gold.v_tasa_organo_mes AS
SELECT organo_id,
       DATE_TRUNC('month', fecha_adjudicacion)::date AS mes,
       COUNT(*)                                      AS lotes_cerrados,
       COUNT(*) FILTER (WHERE baja_concurrencia)     AS lotes_baja_concurrencia
FROM gold.v_lotes_cerrados
GROUP BY organo_id, DATE_TRUNC('month', fecha_adjudicacion);

-- ---------------------------------------------------------------------------
-- v_radar_abiertos: licitaciones publicadas cuyo plazo sigue abierto en la fecha de corte
-- La fecha de corte es la última actualización de la ventana. fin_presentacion viene en
-- hora local, así que el corte se pasa a hora de Madrid antes de comparar.
-- ---------------------------------------------------------------------------
CREATE VIEW gold.v_radar_abiertos AS
WITH corte AS (
    SELECT MAX(ultima_actualizacion) AS fecha_corte FROM gold.licitacion
),
tasa_organo AS (
    SELECT organo_id,
           COUNT(*)                                                AS lotes_cerrados_organo,
           AVG(CASE WHEN baja_concurrencia THEN 1.0 ELSE 0.0 END) AS tasa_baja_organo
    FROM gold.v_lotes_cerrados
    GROUP BY organo_id
),
tasa_procedimiento AS (
    SELECT procedimiento,
           COUNT(*)                                                AS lotes_cerrados_procedimiento,
           AVG(CASE WHEN baja_concurrencia THEN 1.0 ELSE 0.0 END) AS tasa_baja_procedimiento
    FROM gold.v_lotes_cerrados
    GROUP BY procedimiento
)
SELECT li.atom_id,
       li.expediente,
       li.titulo,
       li.enlace,
       li.organo_id,
       o.nombre AS organo_nombre,
       li.procedimiento,
       cp.es_negociado,
       li.tipo_contrato,
       li.cpv_principal,
       li.importe_sin_iva,
       li.n_lotes,
       li.ultimo_fin_presentacion,
       li.origen_rasgos,
       -- Histórico: sin lotes cerrados previos la tasa queda vacía, no a cero
       tor.lotes_cerrados_organo,
       ROUND(tor.tasa_baja_organo, 3)         AS tasa_baja_organo,
       tp.lotes_cerrados_procedimiento,
       ROUND(tp.tasa_baja_procedimiento, 3)   AS tasa_baja_procedimiento,
       c.fecha_corte
FROM gold.licitacion li
CROSS JOIN corte c
JOIN gold.organo o                   ON o.organo_id = li.organo_id
LEFT JOIN gold.cat_procedimiento cp  ON cp.codigo = li.procedimiento
LEFT JOIN tasa_organo tor            ON tor.organo_id = li.organo_id
LEFT JOIN tasa_procedimiento tp      ON tp.procedimiento = li.procedimiento
WHERE li.ultimo_estado = 'PUB'
  AND li.ultimo_fin_presentacion > (c.fecha_corte AT TIME ZONE 'Europe/Madrid');
