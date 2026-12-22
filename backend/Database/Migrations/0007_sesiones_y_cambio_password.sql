-- ====================================================================
-- 0007 - Sesiones revocables y cambio de contraseña propio.
--
-- version_sesion: va dentro del token (claim "sv"). En cada petición el backend la compara con
--   la de la base; si no coincide (o el usuario ya no existe) el token deja de servir al instante.
--   Sube al cambiar la contraseña, el rol o el área. Eliminar al usuario también corta su sesión.
-- debe_cambiar_password: la contraseña la puso el Admin o un jefe (alta o reseteo);
--   la app le pide al usuario cambiarla al entrar.
-- ====================================================================

ALTER TABLE USUARIO
    ADD COLUMN IF NOT EXISTS version_sesion INT NOT NULL DEFAULT 1,
    ADD COLUMN IF NOT EXISTS debe_cambiar_password BOOLEAN NOT NULL DEFAULT FALSE;
