USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_EliminarTarea]    Script Date: 25/11/2026 09:04:56 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[pr_trackit_EliminarTarea]
    @PidTarea INT,
    @PusuarioCreador VARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF @PidTarea IS NULL OR @PidTarea <= 0
        THROW 50023, 'El Id de la tarea debe ser mayor que cero.', 1;

    IF NULLIF(LTRIM(RTRIM(@PusuarioCreador)), '') IS NULL
        THROW 50024, 'El usuario creador es obligatorio.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @EstadoAnterior VARCHAR(20);

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.TRACKIT_Tareas
            WHERE IdTarea = @PidTarea
                AND UsuarioCreador = LTRIM(RTRIM(@PusuarioCreador))
        )
            THROW 50025, 'No existe la tarea o el usuario no es su creador.', 1;

        SELECT @EstadoAnterior = Estado
        FROM dbo.TRACKIT_Tareas
        WHERE IdTarea = @PidTarea;

        UPDATE dbo.TRACKIT_Tareas
        SET Estado = 'Eliminada',
            FechaEliminacion = GETDATE(),
            UsuarioEliminacion = LTRIM(RTRIM(@PusuarioCreador))
        WHERE IdTarea = @PidTarea;

        INSERT INTO dbo.TRACKIT_TareaHistorial
        (
            IdTarea,
            TipoEvento,
            Usuario,
            Descripcion,
            EstadoAnterior,
            EstadoNuevo,
            CampoModificado,
            ValorAnterior,
            ValorNuevo
        )
        VALUES
        (
            @PidTarea,
            'ELIMINADA',
            LTRIM(RTRIM(@PusuarioCreador)),
            N'Tarea eliminada logicamente.',
            @EstadoAnterior,
            'Eliminada',
            'Estado',
            @EstadoAnterior,
            'Eliminada'
        );

        COMMIT TRANSACTION;

        --EXEC dbo.pr_trackit_EnviarCorreoTarea
        --    @PidTarea = @PidTarea;

        SELECT
            @PidTarea AS IdTarea,
            CAST(1 AS BIT) AS Eliminado;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
