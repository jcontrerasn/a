USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_ActualizarTareasVencidas]    Script Date: 7/12/2026 17:02:32 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER PROCEDURE [dbo].[pr_trackit_ActualizarTareasVencidas]
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Hoy DATE = CONVERT(DATE, GETDATE());

    DECLARE @TareasVencidas TABLE
    (
        IdTarea INT NOT NULL PRIMARY KEY,
        EstadoAnterior VARCHAR(20) NULL
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE T
        SET T.Estado = 'Vencida',
            T.FechaModificacion = GETDATE()
        OUTPUT
            INSERTED.IdTarea,
            DELETED.Estado
        INTO @TareasVencidas
        (
            IdTarea,
            EstadoAnterior
        )
        FROM dbo.TRACKIT_Tareas T
        WHERE T.Estado = 'Activa'
            AND T.FechaVencimiento < @Hoy;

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
        SELECT
            TV.IdTarea,
            'TAREA VENCIDA',
            'TRACKIT',
            N'Tarea marcada como vencida automáticamente por la fecha de vencimiento.',
            TV.EstadoAnterior,
            'Vencida',
            'Estado',
            TV.EstadoAnterior,
            'Vencida'
        FROM @TareasVencidas TV;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
