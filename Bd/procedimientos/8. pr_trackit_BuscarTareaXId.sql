USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_BuscarTareaXId]    Script Date: 25/11/2026 09:06:48 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--exec pr_trackit_BuscarTareaXId 20

ALTER PROCEDURE [dbo].[pr_trackit_BuscarTareaXId]
    @PidTarea INT
AS
BEGIN
    SET NOCOUNT ON;

    IF @PidTarea IS NULL OR @PidTarea <= 0
        THROW 50008, 'El Id de la tarea debe ser mayor que cero.', 1;

    -- Primer resultado: datos principales de la tarea.
    SELECT
        TT.Titulo,
		TT.CodigoTarea,
        TT.FechaVencimiento,
        TT.FechaCreacion,
        TT.Descripcion,
		TU.NombreCompleto as UsuarioCreador,
        TT.Estado
    FROM dbo.TRACKIT_Tareas TT inner join TS_USUARIO TU on TT.UsuarioCreador = TU.Usuario
    WHERE IdTarea = @PidTarea;

    -- Segundo resultado: usuarios asignados a la tarea.
    SELECT
        TI.Usuario,
        TU.NombreCompleto
    FROM dbo.TRACKIT_TareaInvolucrados AS TI
    INNER JOIN TS_USUARIO AS TU
        ON TI.Usuario = TU.Usuario
    WHERE TI.IdTarea = @PidTarea
    ORDER BY IdTareaInvolucrado;

    -- Tercer resultado: anotaciones de la tarea.
    SELECT
        TA.IdAnotacion,
        TA.IdTarea,
        TU.NombreCompleto as UsuarioAutor,
        TA.Comentario,
        TA.EsComentarioCierre,
        TA.FechaCreacion
    FROM dbo.TRACKIT_TareaAnotaciones TA inner join TS_USUARIO TU on TA.UsuarioAutor = TU.Usuario
    WHERE IdTarea = @PidTarea
    ORDER BY IdAnotacion;
END;
