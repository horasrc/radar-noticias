-- ==========================================================================
-- Sitio de prueba · P8 · Roles de ejemplo (solo RADAR_PRUEBA)
--   ana_staff      Staff de contenidos: prepara páginas y contenido, no publica
--   gestor_kpis    Gestor de grupos: solo noticias de "KPIs Sucursal" (y "Ofertas navideñas" si existe)
-- El administrador (admin_prueba) lo es por el rol del portal "Administrador RADAR".
-- ==========================================================================
SET NOCOUNT ON;

IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO_ROL WHERE usuario = 'ana_staff' AND activo = 1)
    EXEC PORTAL.RADAR_SP_ROL_GUARDAR @usuarioRol = 'ana_staff', @nombre = N'Ana Torres (staff de contenidos)',
         @claveRol = 'STAFF', @comentario = N'Prepara contenidos de campañas', @usuario = 'semilla';

IF NOT EXISTS (SELECT 1 FROM PORTAL.RADAR_TC_USUARIO_ROL WHERE usuario = 'gestor_kpis' AND activo = 1)
BEGIN
    DECLARE @grupos NVARCHAR(200) = (SELECT STRING_AGG(CONVERT(NVARCHAR(20), id_gpo_noticia), ',')
                                       FROM PORTAL.RADAR_TC_GRUPO_NOTICIA
                                      WHERE activo = 1 AND nombre_gpo_noticia IN (N'KPIs Sucursal', N'Ofertas navideñas'));
    EXEC PORTAL.RADAR_SP_ROL_GUARDAR @usuarioRol = 'gestor_kpis', @nombre = N'Gabriel Ruiz (gestor de KPIs)',
         @claveRol = 'GESTOR', @grupos = @grupos, @comentario = N'Solo actualiza las noticias de indicadores', @usuario = 'semilla';
END;

SELECT usuario, r.clave_rol FROM PORTAL.RADAR_TC_USUARIO_ROL ur JOIN PORTAL.RADAR_TC_ROL r ON r.id_rol = ur.id_rol WHERE ur.activo = 1;
