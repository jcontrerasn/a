USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_ListarTareasFlag]    Script Date: 25/11/2026 09:05:19 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

--exec [pr_trackit_ListarTareasFlag] 'otras', 'lrivera'
--exec [pr_trackit_ListarTareasFlag] 'otras', 'mzuniga'
--exec [pr_trackit_ListarTareasFlag] 'todas', 'jcontrerasn'

ALTER PROCEDURE [dbo].[pr_trackit_ListarTareasFlag]
    @Pflag VARCHAR(20),
    @Pusuario VARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;

    SET @Pflag = LOWER(LTRIM(RTRIM(@Pflag)));

    IF NULLIF(@Pflag, '') IS NULL
        OR @Pflag NOT IN ('creadas', 'asignadas', 'otras', 'todas')
    BEGIN
        RAISERROR(
            'El flag debe ser creadas, asignadas, otras o todas.',
            16,
            1);
        RETURN;
    END;

    SET @Pusuario = LTRIM(RTRIM(@Pusuario));

    IF NULLIF(@Pusuario, '') IS NULL
    BEGIN
        RAISERROR(
            'El usuario es obligatorio.',
            16,
            1);
        RETURN;
    END;

    DECLARE @RolUsuario VARCHAR(100);

    IF @Pflag = 'otras'
    BEGIN
        SELECT TOP (1)
            @RolUsuario = PA.ValorTexto
        FROM dbo.SM_PUESTO PU WITH (NOLOCK)
        INNER JOIN dbo.SM_PARAMETRO PA WITH (NOLOCK)
            ON PA.Id = PU.IdPuesto
        WHERE PU.Estado = 1
            AND PU.Usuario = @Pusuario
            AND PA.ValorTexto IN
            (
                'TecnicoSoporte',
                'ResponsableHardware',
                'ResponsableSoftware',
                'IngenieroRedes',
                'Administrador TrackIT'
            )
        ORDER BY CASE PA.ValorTexto
            WHEN 'Administrador TrackIT' THEN 1
            WHEN 'IngenieroRedes' THEN 2
            WHEN 'ResponsableSoftware' THEN 3
            WHEN 'ResponsableHardware' THEN 4
            WHEN 'TecnicoSoporte' THEN 5
            ELSE 6
        END,
        PU.Id;

        IF NULLIF(@RolUsuario, '') IS NULL
        BEGIN
            RAISERROR(
                'El usuario no esta registrado o no tiene un rol activo.',
                16,
                1);
            RETURN;
        END;
    END;

    DECLARE @TareasSeleccionadas TABLE
    (
        IdTarea INT NOT NULL PRIMARY KEY
    );

    IF @Pflag = 'creadas'
    BEGIN
        -- Flag creadas: tareas creadas por el usuario.
        INSERT INTO @TareasSeleccionadas (IdTarea)
        SELECT T.IdTarea
        FROM dbo.TRACKIT_Tareas T
        WHERE T.UsuarioCreador = @Pusuario;
    END
    ELSE IF @Pflag = 'asignadas'
    BEGIN
        -- Flag asignadas: tareas donde el usuario esta involucrado.
        INSERT INTO @TareasSeleccionadas (IdTarea)
        SELECT T.IdTarea
        FROM dbo.TRACKIT_Tareas T
        WHERE EXISTS
        (
            SELECT 1
            FROM dbo.TRACKIT_TareaInvolucrados TI
            WHERE TI.IdTarea = T.IdTarea
                AND TI.Usuario = @Pusuario
        );
    END
    ELSE IF @Pflag = 'todas'
    BEGIN
        -- Flag todas: tareas activas creadas por el usuario.
        INSERT INTO @TareasSeleccionadas (IdTarea)
        SELECT T.IdTarea
        FROM dbo.TRACKIT_Tareas T
        WHERE T.Estado = 'Activa'
            AND T.UsuarioCreador = @Pusuario;
    END
    ELSE
    BEGIN
        -- Flag otras: tareas donde el usuario no es creador ni involucrado.
        INSERT INTO @TareasSeleccionadas (IdTarea)
        SELECT T.IdTarea
        FROM dbo.TRACKIT_Tareas T
        WHERE T.UsuarioCreador <> @Pusuario
            AND NOT EXISTS
            (
                SELECT 1
                FROM dbo.TRACKIT_TareaInvolucrados TI
                WHERE TI.IdTarea = T.IdTarea
                    AND TI.Usuario = @Pusuario
            )
            AND
            (
                @RolUsuario <> 'TecnicoSoporte'
                OR EXISTS
                (
                    SELECT 1
                    FROM dbo.SM_PUESTO PU WITH (NOLOCK)
                    INNER JOIN dbo.SM_PARAMETRO PA WITH (NOLOCK)
                        ON PA.Id = PU.IdPuesto
                    WHERE PU.Usuario = T.UsuarioCreador
                        AND PU.Estado = 1
                        AND PA.ValorTexto IN
                        (
                            'TecnicoSoporte',
                            'ResponsableHardware',
                            'ResponsableSoftware'
                        )
                )
            );
    END;

    -- Primer resultado: tareas seleccionadas.
    SELECT
        T.IdTarea,
		T.CodigoTarea,
        T.Titulo,
        T.Descripcion,
        T.FechaVencimiento,
        TU.NombreCompleto AS UsuarioCreador,
        RC.NombreRol AS RolUsuarioCreador,
        T.Estado,
        T.FechaCreacion
    FROM dbo.TRACKIT_Tareas T
    INNER JOIN @TareasSeleccionadas TS
        ON TS.IdTarea = T.IdTarea
	INNER JOIN TS_USUARIO TU
		ON T.UsuarioCreador = TU.Usuario
    OUTER APPLY
    (
        SELECT TOP (1)
            PA.ValorTexto AS NombreRol
        FROM dbo.SM_PUESTO PU WITH (NOLOCK)
        INNER JOIN dbo.SM_PARAMETRO PA WITH (NOLOCK)
            ON PA.Id = PU.IdPuesto
        WHERE PU.Estado = 1
            AND PU.Usuario = T.UsuarioCreador
            AND PA.ValorTexto IN
            (
                'TecnicoSoporte',
                'ResponsableHardware',
                'ResponsableSoftware',
                'IngenieroRedes',
                'Administrador TrackIT'
            )
        ORDER BY CASE PA.ValorTexto
            WHEN 'Administrador TrackIT' THEN 1
            WHEN 'IngenieroRedes' THEN 2
            WHEN 'ResponsableSoftware' THEN 3
            WHEN 'ResponsableHardware' THEN 4
            WHEN 'TecnicoSoporte' THEN 5
            ELSE 6
        END,
        PU.Id
    ) RC
    ORDER BY
        T.FechaVencimiento ASC,
        T.FechaCreacion DESC,
        T.IdTarea DESC;

    -- Segundo resultado: involucrados de las tareas seleccionadas.
    SELECT
        TI.IdTareaInvolucrado,
        TI.IdTarea,
        TU.NombreCompleto AS Usuario,
        TI.FechaAsignacion
    FROM dbo.TRACKIT_TareaInvolucrados TI
    INNER JOIN @TareasSeleccionadas TS
        ON TS.IdTarea = TI.IdTarea
	INNER JOIN TS_USUARIO TU
		ON TI.Usuario = TU.Usuario
    ORDER BY
        TI.IdTarea,
        TI.IdTareaInvolucrado;
END;
