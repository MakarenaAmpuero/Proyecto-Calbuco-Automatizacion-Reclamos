-- ============================================================================
-- schema.sql · Proyecto final · Grupo Uno
-- Gestión de reclamos de proveedores · Distribuidora Calbuco (Caso D)
--
-- Reconstruye desde cero la base de datos del proyecto:
--   1. kb_reclamos_calbuco  base de conocimiento vectorial (RAG)
--   2. reclamos             persistencia: un registro por correo procesado
--   3. registro_logs        trazabilidad: una fila por paso del workflow y por falla
--   4. facturas             registro simulado de facturas para verificar folio, proveedor y monto
--
-- Servicio: pgvector del laboratorio (compose.pgvector.yaml), base lab_rag
--   Desde n8n:      host pgvector · puerto 5432 · base lab_rag · usuario lab
--   Desde el equipo: docker compose -f compose.yaml -f "<ruta>/compose.pgvector.yaml" \
--                      exec -T pgvector psql -U lab -d lab_rag -v ON_ERROR_STOP=1 < schema.sql
-- Se puede ejecutar más de una vez: no borra datos (CREATE ... IF NOT EXISTS).
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS vector;

-- ----------------------------------------------------------------------------
-- 1. Base de conocimiento (Avance 2)
--    13 fragmentos de los 4 documentos del Caso D con su vector real de
--    gemini-embedding-001 (3072 dimensiones). La carga la hace el workflow
--    Grupo_Uno_CargaBaseConocimiento.json; no se insertan vectores a mano.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS kb_reclamos_calbuco (
    id          SERIAL       PRIMARY KEY,
    codigo      VARCHAR(10)  UNIQUE NOT NULL,   -- KB-01 ... KB-13
    documento   VARCHAR(80)  NOT NULL,          -- documento de origen del Caso D
    titulo      VARCHAR(120) NOT NULL,
    texto       TEXT         NOT NULL,
    embedding   vector(3072) NOT NULL,
    modelo      VARCHAR(60)  NOT NULL DEFAULT 'gemini-embedding-001',
    creado_en   TIMESTAMPTZ  NOT NULL DEFAULT now()
);

-- ----------------------------------------------------------------------------
-- 2. Persistencia: reclamos
--    Una fila por correo procesado, con la decisión final del workflow.
--    caso_id = message_id del correo (hoy llega por el webhook; con Gmail es el
--    id del mensaje). La clave primaria hace que reprocesar el mismo correo no
--    cree una segunda fila (idempotencia): el workflow consulta antes de insertar
--    y, si ya existe, registra "validación de duplicado" y se detiene.
--    Un hilo (thread_id) puede tener varios casos: cada respuesta del proveedor
--    es un correo nuevo con su propio caso_id.
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS reclamos (
    caso_id                  TEXT          PRIMARY KEY,
    thread_id                TEXT          NOT NULL,
    remitente                TEXT          NOT NULL,
    asunto                   TEXT,
    fecha_recepcion          TIMESTAMPTZ   NOT NULL,

    -- resultado del agente (validado en el nodo "7. Validar salida del agente")
    categoria                TEXT          CHECK (categoria IN (
                                 'consulta_estado', 'diferencia_importe', 'respuesta_anterior',
                                 'ajuste_compensacion', 'multiples_asuntos',
                                 'informacion_incompleta', 'otro')),
    proveedor                TEXT,
    folios                   TEXT[]        NOT NULL DEFAULT '{}',
    -- NULL = el correo no informa monto. Nunca se guarda 0 en su lugar.
    monto_reclamado          NUMERIC(14,0) CHECK (monto_reclamado IS NULL OR monto_reclamado > 0),
    proveedor_estado_erp     TEXT,          -- vigente | suspendido | no_encontrado | error | no_consultado
    distancia_min            NUMERIC(6,4),  -- confianza de la búsqueda RAG (umbral 0,38)

    -- decisión del workflow
    estado                   TEXT          NOT NULL CHECK (estado IN (
                                 'Derivado', 'Pendiente de revisión humana',
                                 'Pendiente de antecedentes', 'Fuera de alcance', 'Cerrado')),
    decision                 TEXT          NOT NULL CHECK (decision IN (
                                 'ASIGNACION_AUTOMATICA', 'DERIVAR_A_PERSONA',
                                 'SOLICITAR_ANTECEDENTES', 'SOLICITAR_COPIA_LEGIBLE', 'DESCARTAR')),
    area_responsable         TEXT,          -- puede ser más de una, p. ej. 'Cuentas por Pagar; Finanzas'
    requiere_revision_humana BOOLEAN       NOT NULL,
    motivo_derivacion        TEXT,          -- regla que se activó, en texto legible
    resumen                  TEXT,
    creado_en                TIMESTAMPTZ   NOT NULL DEFAULT now(),

    -- cierre: lo registra siempre una persona autorizada, nunca el workflow
    resolucion               TEXT,
    cerrado_por              TEXT,
    cerrado_en               TIMESTAMPTZ,
    CONSTRAINT cierre_completo CHECK (
        (estado = 'Cerrado') = (cerrado_en IS NOT NULL AND cerrado_por IS NOT NULL))
);

CREATE INDEX IF NOT EXISTS idx_reclamos_thread ON reclamos (thread_id);
CREATE INDEX IF NOT EXISTS idx_reclamos_estado ON reclamos (estado);

-- ----------------------------------------------------------------------------
-- 3. Trazabilidad: registro_logs
--    Una fila por paso trazado (lo escribe el subworkflow de registro) y una por
--    cada falla (la escribe el Error Workflow), con el mismo caso_id que reclamos.
--    No tiene llave foránea hacia reclamos a propósito: un correo rechazado en la
--    validación, un duplicado o una falla dejan su rastro aquí aunque nunca
--    lleguen a tener fila en reclamos.
--    paso: 'validación de entrada', 'validación de duplicado', 'búsqueda RAG',
--          'decisión del agente', 'verificación de factura', 'derivación', 'persistencia',
--          'falla transitoria', 'falla de datos', 'falla de decisión del negocio'
-- ----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS registro_logs (
    id         SERIAL      PRIMARY KEY,
    caso_id    TEXT        NOT NULL,
    paso       TEXT        NOT NULL,
    dato_clave TEXT,       -- p. ej. 'categoria: diferencia_importe' o 'ejec 1234'
    creado_en  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_registro_logs_caso ON registro_logs (caso_id, id);

-- ----------------------------------------------------------------------------
-- 4. Registro simulado de facturas (también lo carga Grupo_Uno_MaestroFacturas.json)
-- ----------------------------------------------------------------------------
-- Registro SIMULADO de facturas de Calbuco. Folio, proveedor, fechas, orden de compra y
-- monto salen de las facturas del Caso D (REC-01 a REC-04). El estado es un supuesto del
-- laboratorio. F-912 no identifica al emisor, por eso queda sin proveedor.
CREATE TABLE IF NOT EXISTS facturas (
    folio             VARCHAR(20)   PRIMARY KEY,
    proveedor         VARCHAR(20),
    razon_social      VARCHAR(120),
    orden_compra      VARCHAR(20),
    fecha_emision     DATE          NOT NULL,
    fecha_vencimiento DATE          NOT NULL,
    monto_total       NUMERIC(14,0) NOT NULL CHECK (monto_total > 0),
    estado_registro   VARCHAR(30)   NOT NULL DEFAULT 'registrada'
);
INSERT INTO facturas (folio, proveedor, razon_social, orden_compra, fecha_emision, fecha_vencimiento, monto_total) VALUES
  ('F-910', 'P-101', 'Servicios Industriales P-101 SpA', 'OC-9102', '2026-11-12', '2026-12-12', 380800),
  ('F-911', 'P-102', 'Suministros Técnicos P-102 Ltda.',  'OC-9114', '2026-11-15', '2026-12-15', 773500),
  ('F-912', NULL,    NULL,                               'OC-9122', '2026-11-20', '2026-12-20', 452200),
  ('F-913', 'P-101', 'Servicios Industriales P-101 SpA', 'OC-9130', '2026-11-18', '2026-12-18', 309400)
ON CONFLICT (folio) DO NOTHING;
-- Resultado de la verificación en cada caso: verificada | no_encontrada | otro_proveedor |
-- monto_distinto | sin_proveedor | error | no_consultada
ALTER TABLE reclamos ADD COLUMN IF NOT EXISTS factura_estado TEXT;

-- ----------------------------------------------------------------------------
-- Consulta de trazabilidad: historia completa de un caso
--   SELECT r.caso_id, r.estado, r.area_responsable, l.paso, l.dato_clave, l.creado_en
--   FROM registro_logs l LEFT JOIN reclamos r USING (caso_id)
--   WHERE l.caso_id = 'MSG-F2'
--   ORDER BY l.id;
-- ----------------------------------------------------------------------------
