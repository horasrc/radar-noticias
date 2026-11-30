--=============================================================================
-- RADAR · Editor visual de secciones
-- 02 - Datos base: catálogo de la paleta (RADAR_TC_TIPO_BLOQUE)
--
-- Se inserta solo lo que falta (por clave_bloque); se puede ejecutar varias veces.
-- Iconos: clases de Bootstrap Icons (sin el prefijo "bi ").
--=============================================================================

-- USE [INT_COMER]
-- GO

SET NOCOUNT ON;

DECLARE @tipos TABLE (
    clave_bloque  VARCHAR(30),
    nombre_bloque NVARCHAR(100),
    desc_bloque   NVARCHAR(250),
    nivel         VARCHAR(12),
    icono         NVARCHAR(50),
    zona_default  VARCHAR(10),
    ancho_default TINYINT,
    alto_default  INT,
    es_lienzo     BIT,
    posicion      INT
);

INSERT INTO @tipos VALUES
 ('VISTA',          N'Vista',               N'Apunta a una Vista de RADAR; se abre como lienzo para acomodar sus secciones.',      'vista',      N'bi-window-stack',       'centro', 12, NULL, 1, 10),
 ('SECCION',        N'Sección',             N'Apunta a una Sección; pinta sus noticias con RADAR_SP_GET_NOTICIAS_SECCION.',          'seccion',    N'bi-layout-text-window', 'centro', 12, NULL, 1, 20),
 ('GRUPO',          N'Grupo de noticias',   N'Apunta a un Grupo de noticias dentro de una Sección.',                                 'grupo',      N'bi-collection',         'centro',  6, NULL, 0, 30),
 ('CONT_FILA',      N'Contenedor',          N'Caja libre para agrupar bloques; se abre como lienzo.',                                'contenedor', N'bi-bounding-box',       'centro', 12, NULL, 1, 40),
 ('CONT_ENCABEZADO',N'Encabezado',          N'Encabezado fijo del layout (logo, saludo, Ver como, notificaciones). No es noticia.', 'contenedor', N'bi-window-desktop',     'arriba', 12,   64, 0, 50),
 ('CONT_ESPACIO',   N'Espaciador',          N'Espacio vacío para separar bloques.',                                                  'contenedor', N'bi-arrows-expand',      'centro', 12,   24, 0, 60);

INSERT INTO [PORTAL].[RADAR_TC_TIPO_BLOQUE]
    (clave_bloque, nombre_bloque, desc_bloque, nivel, icono, zona_default, ancho_default, alto_default, es_lienzo, posicion,
     activo, fec_ini, fec_fin, fec_act, usr_act, fec_crea, usr_crea)
SELECT t.clave_bloque, t.nombre_bloque, t.desc_bloque, t.nivel, t.icono, t.zona_default, t.ancho_default, t.alto_default, t.es_lienzo, t.posicion,
       1, GETDATE(), '2999-12-31', GETDATE(), SUSER_SNAME(), GETDATE(), SUSER_SNAME()
FROM @tipos t
WHERE NOT EXISTS (SELECT 1 FROM [PORTAL].[RADAR_TC_TIPO_BLOQUE] x WHERE x.clave_bloque = t.clave_bloque);

PRINT CONCAT('Tipos de bloque insertados: ', @@ROWCOUNT);
GO
