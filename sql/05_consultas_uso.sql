-- 05_consultas_uso.sql · Consultas que responden a los usos del producto
--
-- Cada consulta empieza con la pregunta que responde y el resultado esperado. El obtenido
-- (con la carga de 13 meses, corte 31/10/2026) se anota debajo.
-- Ejecución: abrirlo en TablePlus o pgAdmin, después de cargar la base con base_datos.py.


-- ---------------------------------------------------------------------------
-- Consulta 1 · Radar: ¿qué licitaciones abiertas merecen una mirada hoy?
-- Procedimientos abiertos con plazo vigente cuyo órgano suele tener poca competencia.
-- Se exige un mínimo de 5 lotes cerrados para que la tasa signifique algo.
-- Esperado: una lista corta, ordenada por tasa del órgano, con el plazo y el enlace.
-- ---------------------------------------------------------------------------
SELECT titulo,
       organo_nombre,
       importe_sin_iva,
       ultimo_fin_presentacion,
       lotes_cerrados_organo,
       tasa_baja_organo,
       tasa_baja_procedimiento,
       enlace
FROM gold.v_radar_abiertos
WHERE procedimiento IN ('1', '9')          -- abierto y abierto simplificado (MVP)
  AND lotes_cerrados_organo >= 5
ORDER BY tasa_baja_organo DESC, ultimo_fin_presentacion, atom_id
LIMIT 15;
-- Obtenido: de las 372 abiertas en procedimientos abiertos, 268 tienen órgano con al menos
-- 5 lotes cerrados. Las 15 primeras son de órganos con tasas del 80 al 100 %. Alguna entra por
-- un CPV secundario de TI aunque su objeto sea otro (cubre contenedores con cerradura electrónica).


-- ---------------------------------------------------------------------------
-- Consulta 2 · ¿Habría ayudado el radar al decidir?
-- Se toman los lotes de procedimientos abiertos publicados de marzo a mayo de 2026, con sus
-- rasgos de la versión en plazo. Para cada uno, la tasa histórica de su órgano se calcula
-- solo con los meses ANTERIORES a su publicación (lo que el radar habría mostrado ese día).
-- Después se compara con lo que pasó.
-- Se eligen esos meses porque tienen historial detrás y casi todos sus lotes ya están
-- resueltos (entre un 7 y un 11 % sin resultado; ver 04_validar_gold.sql).
-- Esperado: si el radar sirve, los lotes de órganos con tasa alta acaban con baja
-- concurrencia más a menudo que los de órganos con tasa baja.
-- ---------------------------------------------------------------------------
WITH lotes AS (
    SELECT m.atom_id,
           m.lote_id,
           m.organo_id,
           DATE_TRUNC('month', m.fecha_rasgos)::date AS mes_publicacion,
           m.baja_concurrencia
    FROM gold.v_lotes_modelo m
    WHERE m.procedimiento IN ('1', '9')
      AND m.fecha_rasgos >= '2026-03-01' AND m.fecha_rasgos < '2026-06-01'
),
historial AS (
    -- Solo meses de adjudicación anteriores al de publicación: sin mirar al futuro
    SELECT l.atom_id,
           l.lote_id,
           l.baja_concurrencia,
           SUM(t.lotes_cerrados)                                           AS lotes_previos,
           SUM(t.lotes_baja_concurrencia)::numeric / NULLIF(SUM(t.lotes_cerrados), 0) AS tasa_previa
    FROM lotes l
    LEFT JOIN gold.v_tasa_organo_mes t
           ON t.organo_id = l.organo_id
          AND t.mes < l.mes_publicacion
    GROUP BY l.atom_id, l.lote_id, l.baja_concurrencia
)
SELECT CASE WHEN COALESCE(lotes_previos, 0) < 5 THEN '0. Sin historial (menos de 5 lotes)'
            WHEN tasa_previa < 0.30          THEN '1. Tasa del órgano baja (< 30 %)'
            WHEN tasa_previa < 0.60          THEN '2. Tasa del órgano media (30-60 %)'
            ELSE                                  '3. Tasa del órgano alta (>= 60 %)'
       END                                                   AS lo_que_mostraba_el_radar,
       COUNT(*)                                              AS lotes,
       ROUND(100 * AVG(baja_concurrencia::int), 1)           AS pct_baja_concurrencia_real
FROM historial
GROUP BY 1
ORDER BY 1;
-- Obtenido: alta 46,7 % (381 lotes) · media 42,8 % (568) · baja 35,8 % (120) ·
-- sin historial 37,8 % (706). La media de los 1.775 lotes es 41,2 %.
-- La señal va en la dirección esperada, pero es débil: la tasa del órgano sola no basta para
-- decidir. Además, el 40 % de los lotes no tenía historial suficiente de su órgano.


-- ---------------------------------------------------------------------------
-- Consulta 2b · ¿Se mantiene el resultado si se calcula la tasa de otra forma?
-- v_tasa_organo_mes tiene dos puntos discutibles y aquí se mide cuánto pesan:
--   a) Usa la fecha de adjudicación, pero el resultado pudo publicarse más tarde. La variante
--      solo cuenta resultados que ya habían salido en el feed antes de publicarse el lote.
--   b) Mezcla todos los procedimientos, también los negociados. La variante solo cuenta abiertos.
-- Esperado: el mismo orden que en la consulta 2 (alta > media > baja).
-- ---------------------------------------------------------------------------
WITH lotes AS (
    SELECT atom_id, lote_id, organo_id, fecha_rasgos, baja_concurrencia,
           DATE_TRUNC('month', fecha_rasgos)::date AS mes_publicacion
    FROM gold.v_lotes_modelo
    WHERE procedimiento IN ('1', '9')
      AND fecha_rasgos >= '2026-03-01' AND fecha_rasgos < '2026-06-01'
),
cerrados AS (
    -- Lotes cerrados con la primera vez que su resultado aparece en el feed
    SELECT c.organo_id, c.procedimiento, c.fecha_adjudicacion, c.baja_concurrencia, r.publicado
    FROM gold.v_lotes_cerrados c
    JOIN (SELECT atom_id, lote_id, MIN(updated) AS publicado
          FROM silver.resultados
          GROUP BY atom_id, lote_id) r ON r.atom_id = c.atom_id AND r.lote_id = c.lote_id
),
historial AS (
    SELECT l.atom_id,
           l.lote_id,
           l.baja_concurrencia,
           COUNT(*) FILTER (WHERE c.publicado < l.fecha_rasgos)                        AS n_publicados,
           AVG(c.baja_concurrencia::int) FILTER (WHERE c.publicado < l.fecha_rasgos)   AS tasa_publicados,
           COUNT(*) FILTER (WHERE c.procedimiento IN ('1', '9')
                              AND c.fecha_adjudicacion < l.mes_publicacion)            AS n_abiertos,
           AVG(c.baja_concurrencia::int) FILTER (WHERE c.procedimiento IN ('1', '9')
                              AND c.fecha_adjudicacion < l.mes_publicacion)            AS tasa_abiertos
    FROM lotes l
    LEFT JOIN cerrados c ON c.organo_id = l.organo_id
    GROUP BY l.atom_id, l.lote_id, l.baja_concurrencia
),
variantes AS (
    SELECT 'a) Solo resultados ya publicados' AS variante,
           n_publicados AS lotes_previos, tasa_publicados AS tasa_previa, baja_concurrencia
    FROM historial
    UNION ALL
    SELECT 'b) Solo procedimientos abiertos', n_abiertos, tasa_abiertos, baja_concurrencia
    FROM historial
)
SELECT variante,
       CASE WHEN lotes_previos < 5  THEN '0. Sin historial (menos de 5 lotes)'
            WHEN tasa_previa < 0.30 THEN '1. Tasa del órgano baja (< 30 %)'
            WHEN tasa_previa < 0.60 THEN '2. Tasa del órgano media (30-60 %)'
            ELSE                         '3. Tasa del órgano alta (>= 60 %)'
       END                                         AS lo_que_mostraba_el_radar,
       COUNT(*)                                    AS lotes,
       ROUND(100 * AVG(baja_concurrencia::int), 1) AS pct_baja_concurrencia_real
FROM variantes
GROUP BY 1, 2
ORDER BY 1, 2;
-- Obtenido: a) alta 49,1 % (350) · media 42,4 % (576) · baja 32,3 % (124) · sin historial 37,9 % (725)
--           b) alta 50,6 % (180) · media 44,8 % (578) · baja 37,9 % (190) · sin historial 37,4 % (827)
-- El orden se mantiene en las dos, así que el resultado de la consulta 2 no se debe a esos dos puntos.


-- ---------------------------------------------------------------------------
-- Consulta 3 · ¿Dónde se concentra la baja concurrencia?
-- Tasa por procedimiento y tipo de contrato en los lotes cerrados de los 13 meses.
-- Esperado: el negociado sin publicidad muy por encima (casi siempre un solo licitador);
-- abiertos y restringidos entre el 40 y el 50 %.
-- ---------------------------------------------------------------------------
SELECT cp.descripcion                                     AS procedimiento,
       ct.descripcion                                     AS tipo_contrato,
       COUNT(*)                                           AS lotes,
       ROUND(100 * AVG(c.baja_concurrencia::int), 1)      AS pct_baja_concurrencia,
       ROUND(100 * AVG((c.categoria = 'desierto')::int), 1) AS pct_desierto
FROM gold.v_lotes_cerrados c
JOIN gold.licitacion li            ON li.atom_id = c.atom_id
LEFT JOIN gold.cat_procedimiento cp ON cp.codigo = c.procedimiento
LEFT JOIN gold.cat_tipo_contrato ct ON ct.codigo = li.tipo_contrato
GROUP BY cp.descripcion, ct.descripcion
HAVING COUNT(*) >= 100
ORDER BY lotes DESC;
-- Obtenido: negociado sin publicidad 96 % en servicios y 95 % en suministros; abiertos y
-- restringidos del 38 al 47 %, con los suministros siempre por encima de los servicios;
-- normas internas 63-70 %. Se cumple lo esperado.


-- ---------------------------------------------------------------------------
-- Consulta 4 · ¿Qué órganos compran mucho TI con poca competencia?
-- Útil para que una empresa decida a qué perfiles del contratante suscribirse.
-- Esperado: órganos con muchos lotes y tasa claramente por encima del 42 % de los abiertos.
-- ---------------------------------------------------------------------------
SELECT o.nombre                                           AS organo,
       COUNT(*)                                           AS lotes_cerrados,
       ROUND(100 * AVG(c.baja_concurrencia::int), 1)      AS pct_baja_concurrencia,
       COUNT(*) FILTER (WHERE c.categoria = 'desierto')   AS desiertos
FROM gold.v_lotes_cerrados c
JOIN gold.organo o ON o.organo_id = c.organo_id
WHERE c.procedimiento IN ('1', '9')
GROUP BY o.organo_id, o.nombre   -- por id: dos órganos pueden llamarse igual
HAVING COUNT(*) >= 30
ORDER BY pct_baja_concurrencia DESC
LIMIT 15;
-- Obtenido: 15 órganos entre el 59 y el 100 %, sobre todo autoridades portuarias,
-- universidades y mutuas. Se cumple lo esperado, con un aviso: el primero (45 lotes, 100 %) compra
-- análisis de solvencia (CPV principal 66171000), no TI. Entra porque algún CPV secundario es 72 o 48.


-- ---------------------------------------------------------------------------
-- Muestra compartible de gold: data/muestras/gold_*.csv (100 y 200 filas)
-- Sin datos personales: gold no guarda adjudicatarios y los órganos son organismos públicos.
-- Desde la carpeta del repositorio, en macOS o Linux y con la base levantada:
--   docker compose exec -T db psql -U radar -d radar --csv -c "SELECT * FROM gold.v_radar_abiertos ORDER BY atom_id LIMIT 100" > data/muestras/gold_radar_abiertos_muestra.csv
--   docker compose exec -T db psql -U radar -d radar --csv -c "SELECT * FROM gold.v_lotes_modelo ORDER BY atom_id, lote_id LIMIT 200" > data/muestras/gold_lotes_modelo_muestra.csv
-- ---------------------------------------------------------------------------
