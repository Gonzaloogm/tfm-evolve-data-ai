-- 04_validar_gold.sql · Controles de calidad de la capa gold
--
-- Cada control devuelve una fila con el resultado esperado, el obtenido y si cuadra.
-- Los recuentos esperados se calculan con otra consulta (desde silver o desde las tablas),
-- no son cifras fijas: los controles siguen valiendo cuando se cargue un mes nuevo.
--
-- Ejecución: abrirlo en TablePlus o pgAdmin, después de cargar la base con base_datos.py.
-- Todos los controles deben salir con ok = true, salvo el informativo, que sale vacío.

WITH controles (bloque, control, esperado, obtenido) AS (

    -- -----------------------------------------------------------------------
    -- 1. Unicidad de las claves (las PK ya lo impiden; se comprueba igualmente)
    -- -----------------------------------------------------------------------
    SELECT '1 Unicidad', 'organo: organo_id repetidos', 0,
           (SELECT COUNT(*) - COUNT(DISTINCT organo_id) FROM gold.organo)
    UNION ALL
    SELECT '1 Unicidad', 'licitacion: atom_id repetidos', 0,
           (SELECT COUNT(*) - COUNT(DISTINCT atom_id) FROM gold.licitacion)
    UNION ALL
    SELECT '1 Unicidad', 'lote: (atom_id, lote_id) repetidos', 0,
           (SELECT COUNT(*) - COUNT(DISTINCT (atom_id, lote_id)) FROM gold.lote)
    UNION ALL
    SELECT '1 Unicidad', 'licitacion_cpv: (atom_id, cpv) repetidos', 0,
           (SELECT COUNT(*) - COUNT(DISTINCT (atom_id, cpv)) FROM gold.licitacion_cpv)
    UNION ALL
    SELECT '1 Unicidad', 'licitacion_cpv: licitaciones sin un único CPV principal', 0,
           (SELECT COUNT(*) FROM (SELECT atom_id FROM gold.licitacion_cpv
                                  GROUP BY atom_id
                                  HAVING COUNT(*) FILTER (WHERE es_principal) <> 1) x)

    -- -----------------------------------------------------------------------
    -- 2. Nulos en campos obligatorios
    -- -----------------------------------------------------------------------
    UNION ALL
    SELECT '2 Nulos', 'licitacion: organo, procedimiento, tipo, CPV o fecha de rasgos nulos', 0,
           (SELECT COUNT(*) FROM gold.licitacion
            WHERE organo_id IS NULL OR procedimiento IS NULL OR tipo_contrato IS NULL
               OR cpv_principal IS NULL OR fecha_rasgos IS NULL OR origen_rasgos IS NULL)
    UNION ALL
    SELECT '2 Nulos', 'lote: resultado o fecha de adjudicación nulos', 0,
           (SELECT COUNT(*) FROM gold.lote WHERE resultado IS NULL OR fecha_adjudicacion IS NULL)
    UNION ALL
    SELECT '2 Nulos', 'v_lotes_cerrados: variable objetivo nula', 0,
           (SELECT COUNT(*) FROM gold.v_lotes_cerrados WHERE baja_concurrencia IS NULL)
    UNION ALL
    SELECT '2 Nulos', 'licitacion: importes <= 0 (deben llegar como nulos)', 0,
           (SELECT COUNT(*) FROM gold.licitacion WHERE importe_sin_iva <= 0)

    UNION ALL
    -- Rangos válidos
    SELECT '2 Rangos', 'lote: ofertas negativas', 0,
           (SELECT COUNT(*) FROM gold.lote WHERE ofertas < 0)
    UNION ALL
    SELECT '2 Rangos', 'lote: adjudicaciones posteriores a la fecha de corte', 0,
           (SELECT COUNT(*) FROM gold.lote
            WHERE fecha_adjudicacion > (SELECT MAX(ultima_actualizacion) FROM gold.licitacion))
    UNION ALL
    -- Un plazo de varios años solo es normal en un sistema dinámico de adquisición
    -- Hay 1: un sistema de homologación de proveedores con plazo hasta 2080, publicado con
    -- el código 0 y no con el 2. Es correcto y queda documentado en el contrato; si aparecen más, revisarlos.
    SELECT '2 Rangos', 'licitacion: plazos desde 2030 fuera de sistemas dinámicos', 1,
           (SELECT COUNT(*) FROM gold.licitacion
            WHERE fin_presentacion >= '2030-01-01'
              -- IS DISTINCT FROM cuenta también los que no traen código (NULL)
              AND sistema_contratacion IS DISTINCT FROM '2')
    UNION ALL
    SELECT '2 Rangos', 'licitacion: fin de plazo anterior a 2000', 0,
           (SELECT COUNT(*) FROM gold.licitacion WHERE fin_presentacion < '2000-01-01')

    -- -----------------------------------------------------------------------
    -- 3. Integridad referencial: LEFT JOIN ... IS NULL busca registros sin pareja
    -- -----------------------------------------------------------------------
    UNION ALL
    SELECT '3 Claves foráneas', 'lote sin licitación', 0,
           (SELECT COUNT(*) FROM gold.lote l
            LEFT JOIN gold.licitacion li ON li.atom_id = l.atom_id WHERE li.atom_id IS NULL)
    UNION ALL
    SELECT '3 Claves foráneas', 'licitación sin órgano', 0,
           (SELECT COUNT(*) FROM gold.licitacion li
            LEFT JOIN gold.organo o ON o.organo_id = li.organo_id WHERE o.organo_id IS NULL)
    UNION ALL
    SELECT '3 Claves foráneas', 'órgano sin ninguna licitación', 0,
           (SELECT COUNT(*) FROM gold.organo o
            LEFT JOIN gold.licitacion li ON li.organo_id = o.organo_id WHERE li.atom_id IS NULL)
    UNION ALL
    SELECT '3 Claves foráneas', 'licitacion_cpv con CPV fuera de la tabla cpv', 0,
           (SELECT COUNT(*) FROM gold.licitacion_cpv lc
            LEFT JOIN gold.cpv c ON c.cpv = lc.cpv WHERE c.cpv IS NULL)
    UNION ALL
    SELECT '3 Claves foráneas', 'resultado fuera de cat_resultado', 0,
           (SELECT COUNT(*) FROM gold.lote l
            LEFT JOIN gold.cat_resultado cr ON cr.codigo = l.resultado WHERE cr.codigo IS NULL)
    UNION ALL
    SELECT '3 Claves foráneas', 'procedimiento fuera de cat_procedimiento', 0,
           (SELECT COUNT(*) FROM gold.licitacion li
            LEFT JOIN gold.cat_procedimiento cp ON cp.codigo = li.procedimiento WHERE cp.codigo IS NULL)

    -- -----------------------------------------------------------------------
    -- 4. Filas antes y después de cada JOIN de las vistas
    -- -----------------------------------------------------------------------
    UNION ALL
    -- lote con licitacion con cat_resultado: solo salen los 'otro' y los adjudicados sin ofertas
    SELECT '4 JOIN', 'v_lotes_cerrados = lotes desiertos + adjudicados con ofertas',
           (SELECT COUNT(*) FROM gold.lote l JOIN gold.cat_resultado cr ON cr.codigo = l.resultado
            WHERE cr.categoria = 'desierto' OR (cr.categoria = 'adjudicado' AND l.ofertas IS NOT NULL)),
           (SELECT COUNT(*) FROM gold.v_lotes_cerrados)
    UNION ALL
    -- v_lotes_cerrados con licitacion (en plazo) con organo: el JOIN con organo no pierde lotes
    SELECT '4 JOIN', 'v_lotes_modelo = lotes cerrados de licitaciones en plazo',
           (SELECT COUNT(*) FROM gold.v_lotes_cerrados c
            JOIN gold.licitacion li ON li.atom_id = c.atom_id WHERE li.origen_rasgos = 'en_plazo'),
           (SELECT COUNT(*) FROM gold.v_lotes_modelo)
    UNION ALL
    -- La agregación por órgano y mes no pierde ni duplica lotes
    SELECT '4 JOIN', 'suma de v_tasa_organo_mes = lotes cerrados',
           (SELECT COUNT(*) FROM gold.v_lotes_cerrados),
           (SELECT SUM(lotes_cerrados)::int FROM gold.v_tasa_organo_mes)
    UNION ALL
    -- Los LEFT JOIN del radar no duplican licitaciones
    SELECT '4 JOIN', 'v_radar_abiertos: licitaciones repetidas', 0,
           (SELECT COUNT(*) - COUNT(DISTINCT atom_id) FROM gold.v_radar_abiertos)
    UNION ALL
    -- El único JOIN que multiplica filas: por eso ninguna vista une lote con licitacion_cpv
    -- Esperado: lotes por CPV de cada licitación, contados por separado antes de unir
    SELECT '4 JOIN', 'lote con licitacion_cpv = lotes x CPV de cada licitación (multiplica)',
           (SELECT SUM(nl.n * nc.n)::int
            FROM (SELECT atom_id, COUNT(*) AS n FROM gold.lote GROUP BY atom_id) nl
            JOIN (SELECT atom_id, COUNT(*) AS n FROM gold.licitacion_cpv GROUP BY atom_id) nc
              ON nc.atom_id = nl.atom_id),
           (SELECT COUNT(*) FROM gold.lote l JOIN gold.licitacion_cpv lc ON lc.atom_id = l.atom_id)

    -- -----------------------------------------------------------------------
    -- 5. Reconciliación entre silver y gold
    -- -----------------------------------------------------------------------
    UNION ALL
    -- Salen las licitaciones cuya versión de rasgos no tiene órgano
    SELECT '5 Silver-gold', 'licitaciones = expedientes de silver - sin órgano en la versión de rasgos',
           (SELECT COUNT(*) FROM (SELECT DISTINCT ON (atom_id) atom_id, organo_clave
                                  FROM silver.versiones
                                  WHERE es_primera_en_plazo OR es_primera_version
                                  ORDER BY atom_id, es_primera_en_plazo DESC) r
            WHERE r.organo_clave IS NOT NULL),
           (SELECT COUNT(*) FROM gold.licitacion)
    UNION ALL
    SELECT '5 Silver-gold', 'lotes = lotes de silver de licitaciones que están en gold',
           (SELECT COUNT(DISTINCT (r.atom_id, r.lote_id)) FROM silver.resultados r
            JOIN gold.licitacion li ON li.atom_id = r.atom_id),
           (SELECT COUNT(*) FROM gold.lote)
    UNION ALL
    SELECT '5 Silver-gold', 'lote: filas de resultado sumadas = filas de silver en la versión elegida',
           (SELECT COUNT(*) FROM silver.resultados r
            JOIN gold.lote l ON l.atom_id = r.atom_id AND l.lote_id = r.lote_id
                            AND r.updated = l.fecha_resultado),
           (SELECT SUM(n_resultados)::int FROM gold.lote)
    UNION ALL
    SELECT '5 Silver-gold', 'órganos = órganos distintos de las licitaciones',
           (SELECT COUNT(DISTINCT organo_id) FROM gold.licitacion),
           (SELECT COUNT(*) FROM gold.organo)

    -- -----------------------------------------------------------------------
    -- 6. Columnas constantes y lotes sin resultado
    -- -----------------------------------------------------------------------
    UNION ALL
    -- Si apareciera otra moneda habría que añadir la columna a gold
    SELECT '6 Constantes', 'silver: monedas distintas (todo en EUR)', 1,
           (SELECT COUNT(DISTINCT moneda) FROM silver.versiones)
    UNION ALL
    SELECT '6 Constantes', 'silver: valores distintos de adjudicado_sin_ofertas', 1,
           (SELECT COUNT(DISTINCT adjudicado_sin_ofertas) FROM silver.resultados)
    UNION ALL
    -- No es un error: están pendientes de resolver (censura temporal). Se informa la cifra.
    SELECT '6 Sin resultado', 'licitaciones en plazo sin ningún lote (informativo)',
           NULL,
           (SELECT COUNT(*) FROM gold.licitacion li
            LEFT JOIN gold.lote l ON l.atom_id = li.atom_id
            WHERE li.origen_rasgos = 'en_plazo' AND l.atom_id IS NULL)
)
SELECT bloque,
       control,
       esperado,
       obtenido,
       CASE WHEN esperado IS NULL THEN NULL ELSE esperado = obtenido END AS ok
FROM controles
ORDER BY bloque, control;


-- ---------------------------------------------------------------------------
-- Detalle: licitaciones en plazo sin resultado por mes de publicación
-- Explica la censura temporal: cuanto más reciente, más lotes sin resolver.
-- ---------------------------------------------------------------------------
SELECT DATE_TRUNC('month', li.fecha_rasgos)::date                        AS mes_publicacion,
       COUNT(*)                                                           AS licitaciones_en_plazo,
       COUNT(*) FILTER (WHERE l.atom_id IS NULL)                          AS sin_resultado,
       ROUND(100.0 * COUNT(*) FILTER (WHERE l.atom_id IS NULL) / COUNT(*), 1) AS pct_sin_resultado
FROM gold.licitacion li
LEFT JOIN (SELECT DISTINCT atom_id FROM gold.lote) l ON l.atom_id = li.atom_id
WHERE li.origen_rasgos = 'en_plazo'
GROUP BY 1
ORDER BY 1;
