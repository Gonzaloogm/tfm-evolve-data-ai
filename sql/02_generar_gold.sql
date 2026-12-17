-- 02_generar_gold.sql · Rellena las tablas de gold a partir del esquema silver
--
-- Las reglas están explicadas en docs/modelo_datos.md. Resumen:
--   - Rasgos de cada licitación: primera versión en plazo o, si no la hay, primera versión.
--   - Se excluyen las licitaciones cuya versión de rasgos no tiene órgano (L7).
--   - Resultado final de cada lote: versión más reciente con resultado de ese lote y,
--     dentro de ella, la fila de menor orden_resultado.
--
-- Lo ejecuta src/radar/base_datos.py después de cargar la silver. Vacía gold antes de
-- rellenarlo, así que se puede repetir sin duplicar filas.

TRUNCATE gold.lote, gold.licitacion_cpv, gold.licitacion, gold.cpv, gold.organo;

-- Versión de rasgos de cada expediente (una fila por atom_id)
CREATE TEMP TABLE tmp_rasgos ON COMMIT DROP AS
SELECT DISTINCT ON (atom_id)
       v.*,
       CASE WHEN v.es_primera_en_plazo THEN 'en_plazo' ELSE 'primera_version' END AS origen_rasgos
FROM silver.versiones v
WHERE v.es_primera_en_plazo OR v.es_primera_version
-- Si el expediente tiene versión en plazo, va primero y es la que se queda
ORDER BY v.atom_id, v.es_primera_en_plazo DESC;

-- Datos de la última versión y recuentos por expediente
CREATE TEMP TABLE tmp_ultima ON COMMIT DROP AS
SELECT v.atom_id,
       MAX(v.estado)           FILTER (WHERE v.es_ultima_version) AS ultimo_estado,
       MAX(v.fin_presentacion) FILTER (WHERE v.es_ultima_version) AS ultimo_fin_presentacion,
       MAX(v.updated)                                            AS ultima_actualizacion,
       COUNT(*)                                                  AS n_versiones,
       BOOL_OR(v.tiene_borrado)                                  AS tiene_borrado
FROM silver.versiones v
GROUP BY v.atom_id;

-- ---------------------------------------------------------------------------
-- organo: los órganos de las licitaciones de gold, con los datos de su versión más reciente
-- ---------------------------------------------------------------------------
INSERT INTO gold.organo (organo_id, nombre, dir3, nif, tipo_organo, origen_clave)
SELECT DISTINCT ON (v.organo_clave)
       v.organo_clave,
       v.organo_nombre,
       v.organo_dir3,
       v.organo_nif,
       v.tipo_organo,
       o.origen_clave
FROM silver.versiones v
JOIN (
    -- Si alguna versión trae ID_PLATAFORMA, la clave es fiable aunque otras se recuperaran por nombre
    SELECT organo_clave,
           CASE WHEN BOOL_OR(organo_clave_origen = 'ID_PLATAFORMA') THEN 'ID_PLATAFORMA' ELSE 'nombre' END AS origen_clave
    FROM silver.versiones
    WHERE organo_clave IS NOT NULL
    GROUP BY organo_clave
) o ON o.organo_clave = v.organo_clave
WHERE v.organo_clave IN (SELECT organo_clave FROM tmp_rasgos)
-- atom_id desempata si dos versiones tienen la misma fecha, para que el resultado no dependa del motor
ORDER BY v.organo_clave, v.updated DESC, v.atom_id;

-- ---------------------------------------------------------------------------
-- cpv: todos los códigos de las licitaciones de gold (lista cpvs y CPV principal)
-- ---------------------------------------------------------------------------
INSERT INTO gold.cpv (cpv, division)
SELECT codigo, LEFT(codigo, 2)
FROM (
    SELECT string_to_table(r.cpvs, '|') AS codigo FROM tmp_rasgos r WHERE r.organo_clave IS NOT NULL
    UNION
    SELECT r.cpv_principal FROM tmp_rasgos r WHERE r.organo_clave IS NOT NULL
) c
WHERE codigo IS NOT NULL;

-- ---------------------------------------------------------------------------
-- licitacion: una fila por expediente con órgano
-- ---------------------------------------------------------------------------
INSERT INTO gold.licitacion (
    atom_id, expediente, titulo, enlace, organo_id, procedimiento, tipo_contrato,
    subtipo_contrato, cpv_principal, importe_sin_iva, importe_con_iva, valor_estimado,
    importe_atipico, nuts, lugar, duracion, duracion_unidad, urgencia, sistema_contratacion,
    n_lotes, fin_presentacion, fecha_rasgos, origen_rasgos, ultimo_estado,
    ultimo_fin_presentacion, ultima_actualizacion, n_versiones, tiene_borrado
)
SELECT r.atom_id, r.expediente, r.titulo, r.enlace, r.organo_clave, r.procedimiento, r.tipo_contrato,
       r.subtipo_contrato, r.cpv_principal, r.importe_sin_iva, r.importe_con_iva, r.valor_estimado,
       r.importe_atipico, r.nuts, r.lugar, r.duracion, r.duracion_unidad, r.urgencia, r.sistema_contratacion,
       r.n_lotes, r.fin_presentacion, r.updated, r.origen_rasgos, u.ultimo_estado,
       u.ultimo_fin_presentacion, u.ultima_actualizacion, u.n_versiones, u.tiene_borrado
FROM tmp_rasgos r
JOIN tmp_ultima u ON u.atom_id = r.atom_id
WHERE r.organo_clave IS NOT NULL;

-- ---------------------------------------------------------------------------
-- licitacion_cpv: cada CPV de la versión de rasgos, sin repetidos
-- ---------------------------------------------------------------------------
INSERT INTO gold.licitacion_cpv (atom_id, cpv, es_principal)
SELECT DISTINCT r.atom_id, c.codigo, c.codigo = r.cpv_principal
FROM tmp_rasgos r
CROSS JOIN LATERAL string_to_table(r.cpvs, '|') AS c(codigo)
WHERE r.organo_clave IS NOT NULL;

-- ---------------------------------------------------------------------------
-- lote: resultado final de cada lote de las licitaciones de gold
-- ---------------------------------------------------------------------------
INSERT INTO gold.lote (
    atom_id, lote_id, resultado, ofertas, fecha_adjudicacion,
    importe_adjudicacion_sin_iva, n_resultados, fecha_resultado
)
WITH resultados AS (
    -- Fecha de la versión más reciente que trae resultado de cada lote
    SELECT r.*,
           MAX(r.updated) OVER (PARTITION BY r.atom_id, r.lote_id) AS ultima
    FROM silver.resultados r
    WHERE r.atom_id IN (SELECT atom_id FROM gold.licitacion)
),
de_la_ultima AS (
    -- Filas del lote en esa versión: puede haber varias en acuerdos marco
    SELECT r.*,
           COUNT(*)     OVER (PARTITION BY r.atom_id, r.lote_id)                            AS n_resultados,
           ROW_NUMBER() OVER (PARTITION BY r.atom_id, r.lote_id ORDER BY r.orden_resultado) AS fila
    FROM resultados r
    WHERE r.updated = r.ultima
)
SELECT atom_id, lote_id, resultado, ofertas, fecha_adjudicacion,
       importe_adjudicacion_sin_iva, n_resultados, updated
FROM de_la_ultima
WHERE fila = 1;
