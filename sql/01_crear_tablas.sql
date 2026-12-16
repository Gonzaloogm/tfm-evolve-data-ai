-- 01_crear_tablas.sql · Esquemas y tablas de la base del Radar de Oportunidades (PostgreSQL 15)
--
-- Un esquema por capa:
--   silver: copia de la silver en parquet, tal cual la deja src/radar/pipeline.py
--   gold:   modelo relacional descrito en docs/modelo_datos.md
--
-- Se borra y se vuelve a crear todo, así que ejecutarlo dos veces deja la base igual.
-- Lo ejecuta src/radar/base_datos.py, que después carga los catálogos y la silver.

DROP SCHEMA IF EXISTS gold CASCADE;
DROP SCHEMA IF EXISTS silver CASCADE;
CREATE SCHEMA silver;
CREATE SCHEMA gold;

-- ---------------------------------------------------------------------------
-- silver: mismas columnas que los parquet. Los códigos quedan como texto, igual
-- que en la silver; los tipos estrictos y las claves foráneas están en gold.
-- ---------------------------------------------------------------------------

-- Una fila por versión de expediente
CREATE TABLE silver.versiones (
    atom_id                 TEXT        NOT NULL,
    updated                 TIMESTAMPTZ NOT NULL,
    titulo                  TEXT,
    enlace                  TEXT,
    expediente              TEXT,
    estado                  TEXT,
    organo_nombre           TEXT,
    organo_id               TEXT,
    organo_plataforma       TEXT,
    organo_dir3             TEXT,
    organo_nif              TEXT,
    tipo_organo             TEXT,
    tipo_contrato           TEXT,
    subtipo_contrato        TEXT,
    importe_sin_iva         NUMERIC,
    importe_con_iva         NUMERIC,
    valor_estimado          NUMERIC,
    moneda                  TEXT,
    nuts                    TEXT,
    lugar                   TEXT,
    duracion                NUMERIC,
    duracion_unidad         TEXT,
    cpv_principal           TEXT,
    cpvs                    TEXT,
    procedimiento           TEXT,
    urgencia                TEXT,
    sistema_contratacion    TEXT,
    n_lotes                 INTEGER,
    archivo                 TEXT        NOT NULL,
    fin_presentacion        TIMESTAMP,
    importe_invalido        BOOLEAN     NOT NULL,
    importe_atipico         BOOLEAN     NOT NULL,
    estado_desc             TEXT,
    procedimiento_desc      TEXT,
    tipo_contrato_desc      TEXT,
    cpv_division            TEXT,
    cpv_72                  BOOLEAN     NOT NULL,
    cpv_48                  BOOLEAN     NOT NULL,
    procedimiento_negociado BOOLEAN     NOT NULL,
    n_version               INTEGER     NOT NULL,
    versiones_en_muestra    INTEGER     NOT NULL,
    es_primera_version      BOOLEAN     NOT NULL,
    es_ultima_version       BOOLEAN     NOT NULL,
    es_primera_en_plazo     BOOLEAN     NOT NULL,
    tiene_borrado           BOOLEAN     NOT NULL,
    organo_clave            TEXT,
    organo_clave_origen     TEXT,
    PRIMARY KEY (atom_id, updated)
);

-- Una fila por resultado de lote dentro de una versión
CREATE TABLE silver.resultados (
    atom_id                      TEXT        NOT NULL,
    updated                      TIMESTAMPTZ NOT NULL,
    orden_resultado              INTEGER     NOT NULL,
    lote                         TEXT,
    resultado                    TEXT,
    ofertas                      INTEGER,
    fecha_adjudicacion           DATE,
    importe_adjudicacion_sin_iva NUMERIC,
    archivo                      TEXT        NOT NULL,
    adjudicado_sin_ofertas       BOOLEAN     NOT NULL,
    resultado_desc               TEXT,
    lote_id                      TEXT        NOT NULL,
    PRIMARY KEY (atom_id, updated, orden_resultado),
    FOREIGN KEY (atom_id, updated) REFERENCES silver.versiones (atom_id, updated)
);

-- ---------------------------------------------------------------------------
-- gold: catálogos (se cargan desde src/radar/codigos.py)
-- ---------------------------------------------------------------------------

CREATE TABLE gold.cat_estado (
    codigo      VARCHAR(4)   PRIMARY KEY,
    descripcion VARCHAR(100) NOT NULL
);

CREATE TABLE gold.cat_procedimiento (
    codigo       VARCHAR(4)   PRIMARY KEY,
    descripcion  VARCHAR(100) NOT NULL,
    es_negociado BOOLEAN      NOT NULL
);

CREATE TABLE gold.cat_tipo_contrato (
    codigo      VARCHAR(4)   PRIMARY KEY,
    descripcion VARCHAR(100) NOT NULL
);

CREATE TABLE gold.cat_resultado (
    codigo      VARCHAR(4)   PRIMARY KEY,
    descripcion VARCHAR(100) NOT NULL,
    -- La variable objetivo solo usa desierto y adjudicado; el resto no cierra el lote
    categoria   VARCHAR(10)  NOT NULL CHECK (categoria IN ('desierto', 'adjudicado', 'otro'))
);

-- ---------------------------------------------------------------------------
-- gold: entidades (se rellenan con sql/02_generar_gold.sql)
-- ---------------------------------------------------------------------------

-- Órgano de contratación, identificado por su perfil del contratante (ID_PLATAFORMA)
CREATE TABLE gold.organo (
    organo_id    VARCHAR(20)  PRIMARY KEY,
    nombre       VARCHAR(300) NOT NULL,
    dir3         VARCHAR(9),
    nif          VARCHAR(9),  -- no es único: varios órganos pueden compartir NIF
    tipo_organo  VARCHAR(2),
    origen_clave VARCHAR(15)  NOT NULL CHECK (origen_clave IN ('ID_PLATAFORMA', 'nombre'))
);

-- Código CPV (vocabulario común de contratos públicos)
CREATE TABLE gold.cpv (
    cpv      CHAR(8) PRIMARY KEY CHECK (cpv ~ '^[0-9]{8}$'),
    division CHAR(2) NOT NULL
);

-- Expediente: rasgos de la primera versión en plazo o, si no la hay, de la primera versión
CREATE TABLE gold.licitacion (
    atom_id              VARCHAR(100)  PRIMARY KEY,
    expediente           VARCHAR(60),
    titulo               TEXT,
    enlace               VARCHAR(255),
    organo_id            VARCHAR(20)   NOT NULL REFERENCES gold.organo (organo_id),
    procedimiento        VARCHAR(4)    REFERENCES gold.cat_procedimiento (codigo),
    tipo_contrato        VARCHAR(4)    REFERENCES gold.cat_tipo_contrato (codigo),
    subtipo_contrato     VARCHAR(4),
    cpv_principal        CHAR(8)       REFERENCES gold.cpv (cpv),
    importe_sin_iva      NUMERIC(18,4) CHECK (importe_sin_iva > 0),
    importe_con_iva      NUMERIC(18,4),
    valor_estimado       NUMERIC(18,4),
    importe_atipico      BOOLEAN       NOT NULL,
    nuts                 VARCHAR(5),
    lugar                VARCHAR(60),
    duracion             NUMERIC(8,2),
    duracion_unidad      VARCHAR(3),
    urgencia             VARCHAR(2),
    sistema_contratacion VARCHAR(2),
    n_lotes              SMALLINT      CHECK (n_lotes >= 0),
    fin_presentacion     TIMESTAMP,
    fecha_rasgos         TIMESTAMPTZ   NOT NULL,
    origen_rasgos        VARCHAR(15)   NOT NULL CHECK (origen_rasgos IN ('en_plazo', 'primera_version')),
    -- Estado actual: no es un rasgo, solo sirve para saber si la licitación sigue abierta
    ultimo_estado        VARCHAR(4)    NOT NULL REFERENCES gold.cat_estado (codigo),
    -- Plazo vigente: el órgano puede ampliarlo después de publicar, así que se toma de la última versión
    ultimo_fin_presentacion TIMESTAMP,
    ultima_actualizacion TIMESTAMPTZ   NOT NULL,
    n_versiones          SMALLINT      NOT NULL CHECK (n_versiones > 0),
    tiene_borrado        BOOLEAN       NOT NULL
);

-- Relación N:M entre licitación y CPV
CREATE TABLE gold.licitacion_cpv (
    atom_id      VARCHAR(100) NOT NULL REFERENCES gold.licitacion (atom_id),
    cpv          CHAR(8)      NOT NULL REFERENCES gold.cpv (cpv),
    es_principal BOOLEAN      NOT NULL,
    PRIMARY KEY (atom_id, cpv)
);

-- Lote con su resultado final (una fila por lote, no por adjudicatario)
CREATE TABLE gold.lote (
    atom_id                      VARCHAR(100)  NOT NULL REFERENCES gold.licitacion (atom_id),
    lote_id                      VARCHAR(10)   NOT NULL,
    resultado                    VARCHAR(4)    NOT NULL REFERENCES gold.cat_resultado (codigo),
    ofertas                      SMALLINT      CHECK (ofertas >= 0),
    fecha_adjudicacion           DATE,
    importe_adjudicacion_sin_iva NUMERIC(18,4),
    n_resultados                 SMALLINT      NOT NULL CHECK (n_resultados > 0),
    fecha_resultado              TIMESTAMPTZ   NOT NULL,
    PRIMARY KEY (atom_id, lote_id)
);

-- Índices para las uniones y filtros más habituales de las vistas
CREATE INDEX ix_licitacion_organo ON gold.licitacion (organo_id);
CREATE INDEX ix_licitacion_procedimiento ON gold.licitacion (procedimiento);
CREATE INDEX ix_licitacion_cpv_cpv ON gold.licitacion_cpv (cpv);
CREATE INDEX ix_lote_fecha_adjudicacion ON gold.lote (fecha_adjudicacion);
