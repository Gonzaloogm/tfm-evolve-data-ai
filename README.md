# Proyecto Transversal · Máster Data Science e IA (Evolve Academy)

Repositorio común del equipo para el proyecto transversal del máster. Se irá completando actividad a actividad (0 a 8).

## Equipo

| Nombre y apellidos | Rol principal | Usuario de GitHub |
|---|---|---|
| Gonzalo Gardón Martín | Cloud, Backend y MLOps | [@Gonzaloogm](https://github.com/Gonzaloogm) |
| Vanessa Carnero Olivares | Estadística y ML | [@vanessacarn](https://github.com/vanessacarn) |
| Ricardo Jiménez Fosado | Negocio, FinOps y Agile | [@jimenezfosadoricardo-sudo](https://github.com/jimenezfosadoricardo-sudo) |

## Estado del proyecto

**Actividad 2 (SQL y capa gold) en entrega temprana, a la espera de feedback. Idea definitiva: Radar de Oportunidades**, un radar de licitaciones públicas TI con baja concurrencia a partir de los datos abiertos de la Plataforma de Contratación del Sector Público (PLACSP). Problema, usuario, MVP y alcance: [`docs/proyecto.md`](docs/proyecto.md). La decisión y su motivo están en [`docs/decisiones.md`](docs/decisiones.md). Las otras cuatro propuestas siguen documentadas en [`docs/entregas/00_ideas.md`](docs/entregas/00_ideas.md).

## Índice de entregas

| Actividad | Documento |
|---|---|
| 0. Equipo, ideas y repositorio | [docs/entregas/00_ideas.md](docs/entregas/00_ideas.md) |
| 1. Python: fuentes de datos, EDA y limpieza | [docs/entregas/01_python.md](docs/entregas/01_python.md) · notebook [notebooks/01_python.ipynb](notebooks/01_python.ipynb) |
| 2. SQL: modelo relacional y capa gold | [docs/entregas/02_sql.md](docs/entregas/02_sql.md) · modelo [docs/modelo_datos.md](docs/modelo_datos.md) · contrato [docs/contrato_datos.md](docs/contrato_datos.md) · scripts [sql/](sql/) |

Registro de decisiones del proyecto: [docs/decisiones.md](docs/decisiones.md). Bitácora de trabajo (qué se hizo, quién y dónde): [docs/bitacora.md](docs/bitacora.md).

### Exploración de datos (previa a la Actividad 1)

| Contenido | Enlace |
|---|---|
| Radar: análisis de los ficheros mensuales de PLACSP (septiembre y octubre de 2026) | [radar-oportunidades/](radar-oportunidades/README.md) |
| Radar: prueba preliminar de concurrencia en lotes TI | [docs/notas_fuentes/radar_prueba_concurrencia.md](docs/notas_fuentes/radar_prueba_concurrencia.md) |
| RevPAR Pulse: inspección de Inside Airbnb y agenda de Madrid | [docs/notas_fuentes/idea1_gonzalo.md](docs/notas_fuentes/idea1_gonzalo.md) |

## Instrucciones de ejecución

1. Crear el entorno (Python 3.12 o superior; probado con 3.13) e instalar las dependencias:
   ```bash
   python -m venv .venv
   source .venv/bin/activate
   pip install -r requirements.txt
   ```
   En Windows (PowerShell), si `python` no se encuentra o abre la Microsoft Store, usa `py` en su lugar:
   ```powershell
   py -m venv .venv
   .venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```
   Si PowerShell no deja activar el entorno («la ejecución de scripts está deshabilitada»), ejecuta antes `Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass`. Solo afecta a esa ventana.
2. Descargar los ficheros mensuales de PLACSP en `data/raw/placsp/` con `python src/radar/descargar.py 202609 202610`, o a mano, como se explica en [data/README.md](data/README.md).
3. Ejecutar [notebooks/01_python.ipynb](notebooks/01_python.ipynb) de principio a fin. Genera la capa silver de la Actividad 1 (septiembre y octubre de 2026) en `data/silver/`.
4. Para la Actividad 2 (13 meses), descargar de octubre de 2025 a octubre de 2026 y generar la silver con el pipeline:
   ```bash
   python src/radar/descargar.py 202510 202511 202512 202601 202602 202603 202604 202605 202606 202607 202608 202609 202610
   python src/radar/pipeline.py 202510 202610
   ```
5. Levantar PostgreSQL con Docker (Docker Desktop abierto) y crear y cargar la base. Copia `.env.example` como `.env` y cambia la contraseña **antes de arrancar por primera vez**: la base se crea con la contraseña del primer arranque.
   ```bash
   cp .env.example .env              # en Windows (PowerShell): Copy-Item .env.example .env
   docker compose up -d --wait
   python src/radar/base_datos.py
   ```
   `--wait` espera a que PostgreSQL acepte conexiones antes de devolver el control, para que la carga no empiece antes de tiempo.
   En Windows, Docker Desktop necesita WSL 2 y la virtualización activada. Instálalo eligiendo **«All-users installation»** (pide permisos de administrador). Si al abrirlo dice «WSL not installed», ejecuta `wsl --install` en un PowerShell abierto como administrador y pulsa *Restart* (o reinicia si te lo pide). Si aun así falla, comprueba en el Administrador de tareas (Rendimiento → CPU) que pone «Virtualización: Habilitado»; si no, hay que activarla en la BIOS (Intel VT-x o AMD-V/SVM). No hace falta cuenta de Docker: en la pantalla de bienvenida pulsa *Skip*. Antes de seguir, abajo a la izquierda tiene que poner «Engine running».
   `base_datos.py` crea los esquemas `silver` y `gold` (`sql/01_crear_tablas.sql`), carga los catálogos y la silver y ejecuta los scripts de gold que haya en `sql/`. Se puede repetir: rehace la base desde cero sin duplicar filas. Para conectarte con TablePlus o pgAdmin: host `localhost`, puerto `5433` y los datos de tu `.env`.

## Flujo de datos

```mermaid
flowchart LR
    A["PLACSP<br/>ZIP mensuales<br/>sindicación 643"] -->|descargar.py<br/>SHA-256| B[("raw<br/>data/raw/placsp/")]
    B -->|placsp.py<br/>solo CPV 72 y 48| C[("extraído<br/>texto por mes")]
    C -->|limpieza.py<br/>L1-L8| D{"validar"}
    D -->|todo OK| E[("silver<br/>versiones y resultados<br/>parquet")]
    E -.->|Actividad 2<br/>carga y vistas| F[("gold<br/>PostgreSQL")]
    C -.->|Actividad 1<br/>EDA y limpieza| N["notebooks/<br/>01_python.ipynb"]
    N -.-> E
```

`src/radar/pipeline.py` encadena extracción, limpieza, validación y guardado con un solo comando. El notebook de la Actividad 1 hace lo mismo con dos meses y explica cada paso. La capa gold se construye en la Actividad 2 en PostgreSQL, levantado con Docker (ver [docs/modelo_datos.md](docs/modelo_datos.md)).

## Estructura del repositorio

| Carpeta | Contenido |
|---|---|
| `docs/entregas/` | Fichas de cada actividad |
| `docs/notas_fuentes/` | Notas de las comprobaciones de fuentes |
| `notebooks/` | Notebooks ejecutables (EDA y limpieza) |
| `src/radar/` | Código reutilizable: descarga, lectura y limpieza de PLACSP, etiquetas de códigos, pipeline de la silver y carga en PostgreSQL |
| `sql/` | Scripts de la base de datos, numerados en orden de ejecución |
| `data/` | Datos locales (no versionados) y muestras pequeñas en `data/muestras/` |
| `radar-oportunidades/` | Análisis exploratorio previo de los ficheros mensuales (11/11/2026) |

## Datos

Los datos crudos y procesados no se suben al repositorio (ver `.gitignore`). Fuente, condiciones de uso, forma de obtenerlos, diccionario de la capa silver y ubicación de la base de datos con la capa gold: [data/README.md](data/README.md).
