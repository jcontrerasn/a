USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_InsertarNuevaTarea]    Script Date: 4/12/2026 09:14:37 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER PROCEDURE [dbo].[pr_trackit_InsertarNuevaTarea]
    @Ptitulo NVARCHAR(120),
    @Pdescripcion NVARCHAR(MAX),
    @PfechaVencimiento DATE,
    @PusuarioCreador VARCHAR(100),
    @PusuariosInvolucrados NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NULLIF(LTRIM(RTRIM(@Ptitulo)), '') IS NULL
        THROW 50001, 'El titulo es obligatorio.', 1;

    IF NULLIF(LTRIM(RTRIM(@Pdescripcion)), '') IS NULL
        THROW 50002, 'La descripcion es obligatoria.', 1;

    IF @PfechaVencimiento IS NULL
        THROW 50003, 'La fecha de vencimiento es obligatoria.', 1;

    IF NULLIF(LTRIM(RTRIM(@PusuarioCreador)), '') IS NULL
        THROW 50004, 'El usuario creador es obligatorio.', 1;

    DECLARE @Involucrados TABLE
    (
        Usuario VARCHAR(100) NOT NULL PRIMARY KEY
    );

    DECLARE @TextoInvolucrados NVARCHAR(MAX) =
        LTRIM(RTRIM(@PusuariosInvolucrados));
    DECLARE @Posicion INT = 1;
    DECLARE @SiguientePosicion INT;
    DECLARE @UsuarioActual NVARCHAR(MAX);

    WHILE @Posicion <= LEN(@TextoInvolucrados) + 1
    BEGIN
        SET @SiguientePosicion = CHARINDEX(
            ';', @TextoInvolucrados, @Posicion);

        IF @SiguientePosicion = 0
            SET @SiguientePosicion = LEN(@TextoInvolucrados) + 1;

        SET @UsuarioActual = LTRIM(RTRIM(SUBSTRING(
            @TextoInvolucrados,
            @Posicion,
            @SiguientePosicion - @Posicion)));

        IF NULLIF(@UsuarioActual, '') IS NOT NULL
        BEGIN
            IF LEN(@UsuarioActual) > 100
                THROW 50006, 'El usuario involucrado no puede superar los 100 caracteres.', 1;

            IF NOT EXISTS
            (
                SELECT 1
                FROM @Involucrados
                WHERE Usuario = @UsuarioActual
            )
            BEGIN
                INSERT INTO @Involucrados (Usuario)
                VALUES (CONVERT(VARCHAR(100), @UsuarioActual));
            END;
        END;

        SET @Posicion = @SiguientePosicion + 1;
    END;

    DECLARE @InvolucradosNormalizados NVARCHAR(MAX);

    SELECT @InvolucradosNormalizados = STUFF
    (
        (
            SELECT N';' + CONVERT(NVARCHAR(100), Usuario)
            FROM @Involucrados
            ORDER BY Usuario
            FOR XML PATH(''), TYPE
        ).value('.', 'NVARCHAR(MAX)'),
        1,
        1,
        N''
    );

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @IdTarea INT;
        DECLARE @NumeroTarea INT;
        DECLARE @CodigoTarea VARCHAR(20);

        SELECT @NumeroTarea = ISNULL
        (
            MAX(TRY_CONVERT(INT, REPLACE(CodigoTarea, 'TRK-', ''))),
            0
        ) + 1
        FROM dbo.TRACKIT_Tareas WITH (TABLOCKX, HOLDLOCK);

        SET @CodigoTarea = CONCAT('TRK-', @NumeroTarea);

        INSERT INTO dbo.TRACKIT_Tareas
        (
            CodigoTarea,
            Titulo,
            Descripcion,
            FechaVencimiento,
            UsuarioCreador,
            Estado
        )
        VALUES
        (
            @CodigoTarea,
            LTRIM(RTRIM(@Ptitulo)),
            LTRIM(RTRIM(@Pdescripcion)),
            @PfechaVencimiento,
            LTRIM(RTRIM(@PusuarioCreador)),
            'Activa'
        );

        SET @IdTarea = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.TRACKIT_TareaInvolucrados
        (
            IdTarea,
            Usuario
        )
        SELECT
            @IdTarea,
            Usuario
        FROM @Involucrados;

        INSERT INTO dbo.TRACKIT_TareaHistorial
        (
            IdTarea,
            TipoEvento,
            Usuario,
            Descripcion,
            EstadoNuevo,
            CampoModificado,
            ValorAnterior,
            ValorNuevo
        )
        SELECT
            @IdTarea,
            'TAREA CREADA',
            LTRIM(RTRIM(@PusuarioCreador)),
            Datos.DescripcionEvento,
            'Activa',
            Datos.CampoModificado,
            NULL,
            Datos.ValorNuevo
        FROM
        (
            SELECT
                CONVERT(VARCHAR(50), 'Titulo') AS CampoModificado,
                CONVERT(NVARCHAR(MAX), LTRIM(RTRIM(@Ptitulo))) AS ValorNuevo,
                CONVERT(NVARCHAR(MAX), N'Titulo de la tarea registrado.') AS DescripcionEvento
            UNION ALL
            SELECT
                CONVERT(VARCHAR(50), 'Descripcion'),
                CONVERT(NVARCHAR(MAX), LTRIM(RTRIM(@Pdescripcion))),
                CONVERT(NVARCHAR(MAX), N'Descripcion de la tarea registrada.')
            UNION ALL
            SELECT
                CONVERT(VARCHAR(50), 'FechaVencimiento'),
                CONVERT(NVARCHAR(MAX), CONVERT(NVARCHAR(10), @PfechaVencimiento, 23)),
                CONVERT(NVARCHAR(MAX), N'Fecha de vencimiento registrada.')
            UNION ALL
            SELECT
                CONVERT(VARCHAR(50), 'Involucrados'),
                @InvolucradosNormalizados,
                CONVERT(NVARCHAR(MAX), N'Involucrados de la tarea registrados.')
            UNION ALL
            SELECT
                CONVERT(VARCHAR(50), 'Estado'),
                CONVERT(NVARCHAR(MAX), 'Activa'),
                CONVERT(NVARCHAR(MAX), N'Estado.')
        ) AS Datos;

        COMMIT TRANSACTION;



--------------------------------------INICIO CORREO--------------------------------------
		DECLARE @email NVARCHAR(MAX);
		DECLARE @copia NVARCHAR(MAX);
		DECLARE @oculta NVARCHAR(MAX);

		DECLARE @asunto NVARCHAR(250);
		--DECLARE @IdTarea INT = 39;
		DECLARE @urlTarea NVARCHAR(500);

		DECLARE @titulo NVARCHAR(250);
		DECLARE @fechaCaducidad VARCHAR(10);
		DECLARE @descripcion NVARCHAR(MAX);
		DECLARE @descripcionHtml NVARCHAR(MAX);

		DECLARE @anotaciones NVARCHAR(MAX);
		DECLARE @cantidadAnotaciones INT;

		DECLARE @cabecera NVARCHAR(MAX);
		DECLARE @firma NVARCHAR(MAX);
		DECLARE @final NVARCHAR(MAX);
		DECLARE @cadena NVARCHAR(MAX);

		DECLARE @ProfileMail VARCHAR(50);

		SELECT TOP (1)
			@ProfileMail = ValorTexto
		FROM dbo.SM_PARAMETRO WITH (NOLOCK)
		WHERE tipo = 'ProfileMail';

		SELECT TOP (1)
			@titulo = ISNULL(Titulo, ''),
			@fechaCaducidad = ISNULL(
				CONVERT(VARCHAR(10), FechaVencimiento, 103),
				''
			),
			@descripcion = ISNULL(Descripcion, '')
		FROM dbo.TRACKIT_Tareas WITH (NOLOCK)
		WHERE IdTarea = @IdTarea;

		SET @descripcionHtml = REPLACE
		(
			REPLACE(@descripcion, CHAR(13) + CHAR(10), '<br />'),
			CHAR(10),
			'<br />'
		);

		SET @asunto = 'Tarea: ' + ISNULL(@titulo, '');
		SET @urlTarea = 'http://bdserver01/TrackIT/tareas/' +
			CONVERT(VARCHAR(20), @IdTarea);

		SET @cabecera =
			'<div style="font-family: Arial, sans-serif; font-size: 14px; color: #222;">' +
			'<p style="margin: 0 0 18px 0;">Estimados señores:</p>' +
			'<p style="margin: 0 0 18px 0;">' +
				'Se ha registrado la siguiente tarea en el sistema TrackIT.' +
			'</p>' +
			'<hr style="border: 0; border-top: 1px solid #ddd; margin: 0 0 10px 0;" />' +
			'<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>Información de la tarea</strong></p>' +
			'<p style="font-size: 14px; margin: 0 0 10px 0;"><strong>Título:</strong> ' +
				ISNULL(@titulo, '') + '</p>' +
			'<p style="font-size: 14px; margin: 0 0 10px 0;"><strong>Fecha de vencimiento:</strong> ' +
				ISNULL(@fechaCaducidad, '') + '</p>' +
			'<table width="100%" style="border-collapse: collapse; table-layout: auto; margin: 0 0 10px 0;">' +
				'<tr>' +
					'<td width="1%" style="font-size: 14px; white-space: nowrap; vertical-align: top; padding: 0 5px 10px 0;">' +
						'<strong>Descripción:</strong>' +
					'</td>' +
					'<td style="font-size: 14px; vertical-align: top; padding: 0 0 10px 0; word-wrap: break-word; overflow-wrap: break-word;">' +
						ISNULL(@descripcionHtml, '') +
					'</td>' +
				'</tr>' +
			'</table>' +
			'<hr style="border: 0; border-top: 1px solid #ddd; margin: 0 0 10px 0;" />';

		SET @firma =
			'<p style="font-size: 14px; margin: 0px 0 10px 0;">' +
				'Para dar seguimiento a su tarea, por favor dar clic en el siguiente enlace: ' +
				'<a href="' + @urlTarea + '">clic aquí</a>' +
			'</p>' +
			'<p style="margin: 24px 0 0 0;">Atentamente,</p>' +
			'<p style="margin: 0;">' +
				'<strong>Gestión y Control de Servicios TI (TrackIT)</strong><br />' +
				'Desarrollo GTIC – CESEL S.A.' +
			'</p>';

		SET @final =
			'<hr style="border: 0; border-top: 1px solid #ddd; margin: 18px 0 10px 0;" />' +
			'<p style="font-size: 10px; color: #666; margin: 0 0 8px 0;">' +
				'Nota: Esta comunicación ha sido generada automáticamente. Por favor, no responda a este correo. ' +
				'Para cualquier consulta, contacte al personal de Desarrollo GTIC o ingrese una solicitud vía SAIR.' +
			'</p>' +
			'<p style="font-size: 10px; color: #666; margin: 0 0 8px 0;">' +
				'CESEL S.A. – Av. José Gálvez Barrenechea 646, San Isidro, Lima – Perú. ' +
				'Teléfono: (51-1) 7055000.' +
			'</p>' +
			'<p style="color: green; font-size: 11px; margin: 0 0 8px 0;;">' +
				'Antes de imprimir, piense en el medio ambiente.' +
			'</p>' +
			'<p style="font-size: 10px; color: #666; margin: 0">' +
				'Si usted no es destinatario y recibió este correo por error agradeceremos que proceda a borrarlo.' + 
				'Por favor no copie, use ni divulge su contenido.If you are not the intended recipient and receive this e-mail in error, please delete it.Please do not copy, use and not disclose its contents.' +
			'</p>';

		SET @cadena = @cabecera + @firma + @final + '</div>';

		SELECT @email = STUFF
		(
			(
				SELECT ';' + X.Correo
				FROM
				(
					SELECT TOP (1)
						TU.Usuario,
						LTRIM(RTRIM(TU.Correo)) AS Correo
					FROM dbo.TS_USUARIO TU WITH (NOLOCK)
					WHERE TU.Usuario = LTRIM(RTRIM(@PusuarioCreador))
						AND NULLIF(LTRIM(RTRIM(TU.Correo)), '') IS NOT NULL

					UNION ALL

					SELECT
						I.Usuario,
						LTRIM(RTRIM(TU.Correo)) AS Correo
					FROM @Involucrados I
					INNER JOIN dbo.TS_USUARIO TU WITH (NOLOCK)
						ON TU.Usuario = I.Usuario
					WHERE I.Usuario <> LTRIM(RTRIM(@PusuarioCreador))
						AND NULLIF(LTRIM(RTRIM(TU.Correo)), '') IS NOT NULL
				) X
				ORDER BY X.Usuario, X.Correo
				FOR XML PATH(''), TYPE
			).value('.', 'NVARCHAR(MAX)'),
			1,
			1,
			''
		);

		SET @copia = '';
		SET @oculta = '';

        -- Prueba
		-- SET @email = 'jcontrerasn@cesel.com.pe';
		-- SET @copia = '';
		--SET @oculta = 'mzuniga@cesel.com.pe';

		IF LEN(@cadena) > 0
		BEGIN
			EXEC msdb.dbo.sp_send_dbmail
				@profile_name = @ProfileMail,
				@recipients = @email,
				@copy_recipients = @copia,
				@blind_copy_recipients = @oculta,
				@subject = @asunto,
				@body = @cadena,
				@body_format = 'HTML';
		END;

--------------------------------------FIN CORREO--------------------------------------

        -- Primer resultado: tarea creada.
        SELECT
            IdTarea,
            CodigoTarea,
            Titulo,
            Descripcion,
            FechaVencimiento,
            UsuarioCreador,
            Estado,
            FechaCreacion
        FROM dbo.TRACKIT_Tareas
        WHERE IdTarea = @IdTarea;

        -- Segundo resultado: usuarios involucrados registrados.
        SELECT
            IdTareaInvolucrado,
            IdTarea,
            Usuario,
            FechaAsignacion
        FROM dbo.TRACKIT_TareaInvolucrados
        WHERE IdTarea = @IdTarea
        ORDER BY IdTareaInvolucrado;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
