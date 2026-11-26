USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_ListarPersonalTrackITXFiltro]    Script Date: 25/11/2026 09:06:02 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER PROCEDURE [dbo].[pr_trackit_ListarPersonalTrackITXFiltro]

	@Pfiltro_c VARCHAR(50)

AS
BEGIN

	SELECT DISTINCT  U.[Usuario]
      ,U.[NombreCompleto]
      ,U.[Area]
      ,U.[Correo]
  FROM [dbo].[TS_USUARIO] U with(nolock)
  INNER JOIN SM_PUESTO SP with(nolock) ON SP.[Usuario] = U.[Usuario] 
  WHERE 
  (U.[Usuario] + ' - ' + U.[NombreCompleto]) like '%'+@Pfiltro_c+'%'
  AND U.[Ind_Activo] = 1 AND SP.Estado = 1
  AND U.[NombreCompleto] IS NOT NULL
  AND SP.IdPuesto in (52,54, 433, 434, 435)
  ORDER BY U.[NombreCompleto] ASC

END

