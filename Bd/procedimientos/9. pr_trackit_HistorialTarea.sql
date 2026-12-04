USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_HistorialTarea]    Script Date: 25/11/2026 09:08:07 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--exec [pr_trackit_HistorialTarea] 19

ALTER PROCEDURE [dbo].[pr_trackit_HistorialTarea]
	@PidTarea INT
AS
BEGIN
	SET NOCOUNT ON;

	IF @PidTarea IS NULL OR @PidTarea <= 0
		THROW 50026, 'El Id de la tarea debe ser mayor que cero.', 1;

	IF NOT EXISTS
	(
		SELECT 1
		FROM dbo.TRACKIT_Tareas
		WHERE IdTarea = @PidTarea
	)
		THROW 50027, 'No existe una tarea con el Id indicado.', 1;

	SELECT
		TH.IdHistorial,
		TH.IdTarea,
		TH.TipoEvento,
		COALESCE(TU.NombreCompleto, TH.Usuario) AS Usuario,
		TH.FechaEvento,
		TH.Descripcion,
		TH.EstadoAnterior,
		TH.EstadoNuevo,
		TH.IdAnotacion,
		TH.CampoModificado,
		TH.ValorAnterior,
		TH.ValorNuevo
	FROM dbo.TRACKIT_TareaHistorial TH
	LEFT JOIN dbo.TS_USUARIO TU
		ON TH.Usuario = TU.Usuario
	WHERE TH.IdTarea = @PidTarea
	ORDER BY TH.FechaEvento ASC, TH.IdHistorial ASC;
END
