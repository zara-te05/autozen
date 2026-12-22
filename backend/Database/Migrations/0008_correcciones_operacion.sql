-- ====================================================================
-- 0008 - Correcciones de operación.
--
-- 1. USUARIO.activo: dar de baja a quien ya tiene proyectos o compras sin perder el historial.
-- 2. Usuario para iniciar sesión sin distinguir mayúsculas (Jefe = jefe).
-- 3. OPERACIONES.version: detecta cuando dos personas editan el mismo proyecto.
-- 4. PROYECTO_TAREA: checklist real de cada proyecto.
-- 5. Vales y préstamos cancelados: se conservan con quién y cuándo los canceló.
-- ====================================================================

-- ---------- 1. Baja de usuarios ----------
ALTER TABLE USUARIO ADD COLUMN IF NOT EXISTS activo BOOLEAN NOT NULL DEFAULT TRUE;

-- ---------- 2. Usuario único sin distinguir mayúsculas ----------
-- Si ya hubiera cuentas repetidas (Jefe y jefe) no se crea el índice, para no impedir que arranque la API.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM USUARIO GROUP BY lower(username) HAVING COUNT(*) > 1) THEN
        CREATE UNIQUE INDEX IF NOT EXISTS ux_usuario_username_lower ON USUARIO (lower(username));
    END IF;
END $$;

-- ---------- 3. Versión del proyecto ----------
ALTER TABLE OPERACIONES ADD COLUMN IF NOT EXISTS version INT NOT NULL DEFAULT 1;

-- ---------- 4. Checklist ----------
CREATE TABLE IF NOT EXISTS PROYECTO_TAREA (
    id_tarea SERIAL PRIMARY KEY,
    operacion_id INT NOT NULL REFERENCES OPERACIONES(id_operacion) ON DELETE CASCADE,
    titulo VARCHAR(200) NOT NULL,
    completada BOOLEAN NOT NULL DEFAULT FALSE,
    completada_por VARCHAR(120),
    fecha_completada TIMESTAMP
);
CREATE INDEX IF NOT EXISTS ix_proyecto_tarea_operacion ON PROYECTO_TAREA (operacion_id);

-- ---------- 5. Cancelaciones con historial ----------
ALTER TABLE SOLICITUD_ALMACEN
    ADD COLUMN IF NOT EXISTS cancelado BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS cancelado_por VARCHAR(120),
    ADD COLUMN IF NOT EXISTS fecha_cancelacion TIMESTAMP;
ALTER TABLE EQUIPO_ALMACEN
    ADD COLUMN IF NOT EXISTS cancelado BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS cancelado_por VARCHAR(120),
    ADD COLUMN IF NOT EXISTS fecha_cancelacion TIMESTAMP;
