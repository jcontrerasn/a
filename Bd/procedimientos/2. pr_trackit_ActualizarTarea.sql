USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_ActualizarTarea]    Script Date: 10/12/2026 07:55:02 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO

ALTER PROCEDURE [dbo].[pr_trackit_ActualizarTarea]
    @PidTarea INT,
    @Ptitulo NVARCHAR(120),
    @Pdescripcion NVARCHAR(MAX),
    @PfechaVencimiento DATE,
    @PusuariosInvolucrados NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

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


    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @EstadoAnterior VARCHAR(20);
        DECLARE @UsuarioHistorial VARCHAR(100);
        DECLARE @TituloAnterior NVARCHAR(120);
        DECLARE @DescripcionAnterior NVARCHAR(MAX);
        DECLARE @FechaVencimientoAnterior DATE;
        DECLARE @InvolucradosAnteriores NVARCHAR(MAX);
        DECLARE @InvolucradosNuevos NVARCHAR(MAX);
        DECLARE @TituloNuevo NVARCHAR(120) = LTRIM(RTRIM(@Ptitulo));
        DECLARE @DescripcionNueva NVARCHAR(MAX) = LTRIM(RTRIM(@Pdescripcion));
        DECLARE @EstadoNuevo VARCHAR(20);

        DECLARE @HistorialActualizacion TABLE
        (
            IdHistorial INT NOT NULL PRIMARY KEY
        );

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.TRACKIT_Tareas
            WHERE IdTarea = @PidTarea
        )
            THROW 50017, 'No existe una tarea con el Id indicado.', 1;

        SELECT
            @EstadoAnterior = Estado,
            @UsuarioHistorial = UsuarioCreador,
            @TituloAnterior = Titulo,
            @DescripcionAnterior = Descripcion,
            @FechaVencimientoAnterior = FechaVencimiento
        FROM dbo.TRACKIT_Tareas
        WHERE IdTarea = @PidTarea;

        SET @EstadoNuevo = @EstadoAnterior;

        IF @EstadoAnterior = 'Vencida'
           AND @PfechaVencimiento >= CONVERT(DATE, GETDATE())
        BEGIN
            SET @EstadoNuevo = 'Activa';
        END;

        SELECT @InvolucradosAnteriores = STUFF
        (
            (
                SELECT ';' + TI.Usuario
                FROM dbo.TRACKIT_TareaInvolucrados AS TI
                WHERE TI.IdTarea = @PidTarea
                ORDER BY TI.Usuario
                FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)'),
            1,
            1,
            ''
        );

        SELECT @InvolucradosNuevos = STUFF
        (
            (
                SELECT ';' + I.Usuario
                FROM @Involucrados AS I
                ORDER BY I.Usuario
                FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)'),
            1,
            1,
            ''
        );

        UPDATE dbo.TRACKIT_Tareas
        SET
            Titulo = @TituloNuevo,
            Descripcion = @DescripcionNueva,
            FechaVencimiento = @PfechaVencimiento,
            Estado = @EstadoNuevo,
            FechaModificacion = GETDATE()
        WHERE IdTarea = @PidTarea;

        -- Se reemplazan los involucrados actuales por los recibidos.
        DELETE FROM dbo.TRACKIT_TareaInvolucrados
        WHERE IdTarea = @PidTarea;

        INSERT INTO dbo.TRACKIT_TareaInvolucrados
        (
            IdTarea,
            Usuario
        )
        SELECT
            @PidTarea,
            Usuario
        FROM @Involucrados;

        IF ISNULL(@TituloAnterior, N'') <> ISNULL(@TituloNuevo, N'')
        BEGIN
            INSERT INTO dbo.TRACKIT_TareaHistorial
            (
                IdTarea, TipoEvento, Usuario, Descripcion,
                EstadoAnterior, EstadoNuevo,
                CampoModificado, ValorAnterior, ValorNuevo
            )
            OUTPUT INSERTED.IdHistorial
                INTO @HistorialActualizacion (IdHistorial)
            VALUES
            (
                @PidTarea, 'TAREA ACTUALIZADA', @UsuarioHistorial,
                N'Titulo actualizado.', @EstadoAnterior, @EstadoNuevo,
                'Titulo', @TituloAnterior, @TituloNuevo
            );
        END;

        IF ISNULL(@DescripcionAnterior, N'') <> ISNULL(@DescripcionNueva, N'')
        BEGIN
            INSERT INTO dbo.TRACKIT_TareaHistorial
            (
                IdTarea, TipoEvento, Usuario, Descripcion,
                EstadoAnterior, EstadoNuevo,
                CampoModificado, ValorAnterior, ValorNuevo
            )
            OUTPUT INSERTED.IdHistorial
                INTO @HistorialActualizacion (IdHistorial)
            VALUES
            (
                @PidTarea, 'TAREA ACTUALIZADA', @UsuarioHistorial,
                N'Descripcion actualizada.', @EstadoAnterior, @EstadoNuevo,
                'Descripcion', @DescripcionAnterior, @DescripcionNueva
            );
        END;

        IF ISNULL(@FechaVencimientoAnterior, '19000101') <> @PfechaVencimiento
        BEGIN
            INSERT INTO dbo.TRACKIT_TareaHistorial
            (
                IdTarea, TipoEvento, Usuario, Descripcion,
                EstadoAnterior, EstadoNuevo,
                CampoModificado, ValorAnterior, ValorNuevo
            )
            OUTPUT INSERTED.IdHistorial
                INTO @HistorialActualizacion (IdHistorial)
            VALUES
            (
                @PidTarea, 'TAREA ACTUALIZADA', @UsuarioHistorial,
                N'Fecha de vencimiento actualizada.', @EstadoAnterior, @EstadoNuevo,
                'FechaVencimiento',
                CONVERT(NVARCHAR(10), @FechaVencimientoAnterior, 23),
                CONVERT(NVARCHAR(10), @PfechaVencimiento, 23)
            );
        END;

        IF ISNULL(@InvolucradosAnteriores, N'') <> ISNULL(@InvolucradosNuevos, N'')
        BEGIN
            INSERT INTO dbo.TRACKIT_TareaHistorial
            (
                IdTarea, TipoEvento, Usuario, Descripcion,
                EstadoAnterior, EstadoNuevo,
                CampoModificado, ValorAnterior, ValorNuevo
            )
            OUTPUT INSERTED.IdHistorial
                INTO @HistorialActualizacion (IdHistorial)
            VALUES
            (
                @PidTarea, 'TAREA ACTUALIZADA', @UsuarioHistorial,
                N'Involucrados actualizados.', @EstadoAnterior, @EstadoNuevo,
                'Involucrados', @InvolucradosAnteriores, @InvolucradosNuevos
            );
        END;

        IF ISNULL(@EstadoAnterior, '') <> ISNULL(@EstadoNuevo, '')
        BEGIN
            INSERT INTO dbo.TRACKIT_TareaHistorial
            (
                IdTarea, TipoEvento, Usuario, Descripcion,
                EstadoAnterior, EstadoNuevo,
                CampoModificado, ValorAnterior, ValorNuevo
            )
            OUTPUT INSERTED.IdHistorial
                INTO @HistorialActualizacion (IdHistorial)
            VALUES
            (
                @PidTarea, 'TAREA ACTUALIZADA', @UsuarioHistorial,
                N'Estado actualizado automáticamente por la fecha de vencimiento.',
                @EstadoAnterior, @EstadoNuevo,
                'Estado', @EstadoAnterior, @EstadoNuevo
            );
        END;

        COMMIT TRANSACTION;

		--------------------------------------INICIO CORREO--------------------------------------

        DECLARE @email NVARCHAR(MAX);
        DECLARE @copia NVARCHAR(MAX);
        DECLARE @oculta NVARCHAR(MAX);

        DECLARE @asunto NVARCHAR(250);
        DECLARE @urlTarea NVARCHAR(500);

        DECLARE @titulo NVARCHAR(250);
        DECLARE @fechaCaducidad VARCHAR(10);
        DECLARE @descripcion NVARCHAR(MAX);
        DECLARE @descripcionHtml NVARCHAR(MAX);

        DECLARE @anotaciones NVARCHAR(MAX);
        DECLARE @cantidadAnotaciones INT;
        DECLARE @cambios NVARCHAR(MAX);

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
        WHERE IdTarea = @PidTarea;

        SET @descripcionHtml = REPLACE
        (
            REPLACE
            (
                REPLACE
                (
                    @descripcion,
                    CHAR(9),
                    '&nbsp;&nbsp;&nbsp;&nbsp;'
                ),
                '&#x9;',
                '&nbsp;&nbsp;&nbsp;&nbsp;'
            ),
            '&#9;',
            '&nbsp;&nbsp;&nbsp;&nbsp;'
        );

        SET @descripcionHtml = REPLACE
        (
            REPLACE(@descripcionHtml, CHAR(13) + CHAR(10), '<br />'),
            CHAR(10),
            '<br />'
        );

        SET @descripcionHtml = REPLACE
        (
            @descripcionHtml,
            '<p>',
            '<p style="margin: 6px 0;">'
        );

        SET @descripcionHtml = REPLACE
        (
            @descripcionHtml,
            '<P>',
            '<p style="margin: 6px 0;">'
        );

        SET @asunto = 'Tarea: ' + ISNULL(@titulo, '');
        SET @urlTarea = 'http://bdserver01/TrackIT/tareas/' +
            CONVERT(VARCHAR(20), @PidTarea);

        SELECT @cambios =
        (
            SELECT
                '<div style="margin-bottom: 10px;">' +
                '<div style="font-size: 14px; margin: 0;">' +
                    '&#8226;&nbsp;' +
                    '<strong>' +
                    CASE H.CampoModificado
                        WHEN 'Titulo' THEN 'Título'
                        WHEN 'Descripcion' THEN 'Descripción'
                        WHEN 'FechaVencimiento' THEN 'Fecha de vencimiento'
                        WHEN 'Involucrados' THEN 'Usuarios involucrados'
                        WHEN 'Estado' THEN 'Estado'
                        ELSE H.CampoModificado
                    END +
                    ':</strong><br />' +
                    '<div>-> Valor anterior:</div>' +
                    '<div style="padding-left: 14px;">' +
                    ISNULL
                    (
                        CASE
                            WHEN H.CampoModificado = 'FechaVencimiento'
                                 AND NULLIF(H.ValorAnterior, '') IS NOT NULL
                            THEN CONVERT(VARCHAR(10), CONVERT(DATE, H.ValorAnterior, 23), 103)
                            ELSE DH.ValorAnteriorHtml
                        END,
                        '(vacío)'
                    ) +
                    '</div>' +
                    '<div style="margin-top: 6px;">-> Valor actualizado:</div>' +
                    '<div style="padding-left: 14px;">' +
                    ISNULL
                    (
                        CASE
                            WHEN H.CampoModificado = 'FechaVencimiento'
                                 AND NULLIF(H.ValorNuevo, '') IS NOT NULL
                            THEN CONVERT(VARCHAR(10), CONVERT(DATE, H.ValorNuevo, 23), 103)
                            ELSE DH.ValorNuevoHtml
                        END,
                        '(vacío)'
                    ) +
                    '</div>' +
                '</div>' +
                '</div>'
            FROM dbo.TRACKIT_TareaHistorial H WITH (NOLOCK)
            INNER JOIN @HistorialActualizacion HA
                ON HA.IdHistorial = H.IdHistorial
            CROSS APPLY
            (
                SELECT
                    CASE
                        WHEN H.CampoModificado = 'Descripcion' THEN
                            REPLACE
                            (
                                REPLACE
                                (
                                    REPLACE
                                    (
                                        REPLACE
                                        (
                                            REPLACE
                                            (
                                                ISNULL(H.ValorAnterior, N''),
                                                CHAR(9),
                                                N'&nbsp;&nbsp;&nbsp;&nbsp;'
                                            ),
                                            N'&#x9;',
                                            N'&nbsp;&nbsp;&nbsp;&nbsp;'
                                        ),
                                        N'&#9;',
                                        N'&nbsp;&nbsp;&nbsp;&nbsp;'
                                    ),
                                    CHAR(13) + CHAR(10),
                                    N'<br />'
                                ),
                                CHAR(10),
                                N'<br />'
                            )
                        ELSE H.ValorAnterior
                    END AS ValorAnteriorConSaltos,
                    CASE
                        WHEN H.CampoModificado = 'Descripcion' THEN
                            REPLACE
                            (
                                REPLACE
                                (
                                    REPLACE
                                    (
                                        REPLACE
                                        (
                                            REPLACE
                                            (
                                                ISNULL(H.ValorNuevo, N''),
                                                CHAR(9),
                                                N'&nbsp;&nbsp;&nbsp;&nbsp;'
                                            ),
                                            N'&#x9;',
                                            N'&nbsp;&nbsp;&nbsp;&nbsp;'
                                        ),
                                        N'&#9;',
                                        N'&nbsp;&nbsp;&nbsp;&nbsp;'
                                    ),
                                    CHAR(13) + CHAR(10),
                                    N'<br />'
                                ),
                                CHAR(10),
                                N'<br />'
                            )
                        ELSE H.ValorNuevo
                    END AS ValorNuevoConSaltos
            ) DH0
            CROSS APPLY
            (
                SELECT
                    CASE
                        WHEN H.CampoModificado = 'Descripcion' THEN
                            REPLACE
                            (
                                REPLACE
                                (
                                    DH0.ValorAnteriorConSaltos,
                                    N'<p>',
                                    N'<p style="margin: 6px 0;">'
                                ),
                                N'<P>',
                                N'<p style="margin: 6px 0;">'
                            )
                        ELSE DH0.ValorAnteriorConSaltos
                    END AS ValorAnteriorHtml,
                    CASE
                        WHEN H.CampoModificado = 'Descripcion' THEN
                            REPLACE
                            (
                                REPLACE
                                (
                                    DH0.ValorNuevoConSaltos,
                                    N'<p>',
                                    N'<p style="margin: 6px 0;">'
                                ),
                                N'<P>',
                                N'<p style="margin: 6px 0;">'
                            )
                        ELSE DH0.ValorNuevoConSaltos
                    END AS ValorNuevoHtml
            ) DH
            WHERE H.CampoModificado IS NOT NULL
            ORDER BY H.IdHistorial
            FOR XML PATH(''), TYPE
        ).value('.', 'NVARCHAR(MAX)');

        SET @cambios = ISNULL
        (
            NULLIF(@cambios, ''),
            '<p style="font-size: 14px; margin: 0 0 10px 0;">No se registraron cambios.</p>'
        );

        SELECT @cantidadAnotaciones = COUNT(*)
        FROM dbo.TRACKIT_TareaAnotaciones WITH (NOLOCK)
        WHERE IdTarea = @PidTarea;

        SELECT @anotaciones =
        (
            SELECT
                '<div style="margin-bottom: 14px;">' +
                '<p style="font-size: 14px; margin: 0 0 6px 0;">' +
                    '&#8226;&nbsp;' +
                    ISNULL(
                        FORMAT(TA.FechaCreacion, 'dd/MM/yyyy hh:mm tt') +
                            ' - ' +
                            COALESCE(
                                NULLIF(TU.NombreCompleto, ''),
                                TA.UsuarioAutor),
                        ''
                    ) +
                '</p>' +
                '<div style="font-size: 14px; margin: 0; padding-left: 14px;">' +
                    REPLACE
                    (
                        REPLACE
                        (
                            REPLACE
                            (
                                REPLACE
                                (
                                    REPLACE
                                    (
                                        REPLACE
                                        (
                                            REPLACE(
                                                ISNULL(CONVERT(NVARCHAR(MAX), TA.Comentario), ''),
                                                CHAR(9),
                                                '&nbsp;&nbsp;&nbsp;&nbsp;'
                                            ),
                                            '&#x9;',
                                            '&nbsp;&nbsp;&nbsp;&nbsp;'
                                        ),
                                        '&#9;',
                                        '&nbsp;&nbsp;&nbsp;&nbsp;'
                                    ),
                                    CHAR(13) + CHAR(10),
                                    '<br />'
                                ),
                                CHAR(10),
                                '<br />'
                            ),
                            '<p>',
                            '<p style="margin: 6px 0;">'
                        ),
                        '<P>',
                        '<p style="margin: 6px 0;">'
                    ) +
                '</div>' +
                CASE
                    WHEN TA.EsComentarioCierre = 1 THEN
                        '<p style="font-size: 14px; margin: 6px 0 0 0; padding-left: 14px;">' +
                        '<strong>Es comentario de cierre: Si</strong>' +
                        '</p>'
                    ELSE ''
                END +
                '</div>'
            FROM dbo.TRACKIT_TareaAnotaciones TA WITH (NOLOCK)
            LEFT JOIN dbo.TS_USUARIO TU WITH (NOLOCK)
                ON TU.Usuario = TA.UsuarioAutor
            WHERE TA.IdTarea = @PidTarea
            ORDER BY TA.FechaCreacion DESC, TA.IdAnotacion DESC
            FOR XML PATH(''), TYPE
        ).value('.', 'NVARCHAR(MAX)');

        SET @anotaciones = ISNULL
        (
            NULLIF(@anotaciones, ''),
            '<p style="font-size: 14px; margin: 0 0 10px 0;">No hay anotaciones registradas.</p>'
        );

        SET @cabecera =
            '<div style="font-family: Arial, sans-serif; font-size: 14px; color: #222;">' +
            '<p style="margin: 0 0 18px 0;">Estimados señores:</p>' +
            '<p style="margin: 0 0 18px 0;">' +
                'Se ha actualizado la siguiente tarea en el sistema TrackIT.' +
            '</p>' +
            '<hr style="border: 0; border-top: 1px solid #ddd; margin: 0 0 10px 0;" />' +
            '<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>Información de la tarea</strong></p>' +
            '<p style="font-size: 14px; margin: 0 0 10px 0;"><strong>Título:</strong> ' +
                ISNULL(@titulo, '') + '</p>' +
            '<p style="font-size: 14px; margin: 0 0 10px 0;"><strong>Fecha de vencimiento:</strong> ' +
                ISNULL(@fechaCaducidad, '') + '</p>' +
            '<div style="font-size: 14px; margin: 0 0 6px 0;">' +
                '<strong>Descripción:</strong>' +
            '</div>' +
            '<div style="font-size: 14px; margin: 0 0 10px 14px; word-wrap: break-word; overflow-wrap: break-word;">' +
                ISNULL(@descripcionHtml, '') +
            '</div>' +
            '<hr style="border: 0; border-top: 1px solid #ddd; margin: 0 0 10px 0;" />' +
            '<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>Cambios realizados</strong></p>' +
            @cambios +
            '<hr style="border: 0; border-top: 1px solid #ddd; margin: 0 0 10px 0;" />' +
            '<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>Historial de anotaciones (' +
                CONVERT(VARCHAR(10), @cantidadAnotaciones) + ')</strong></p>' +
            @anotaciones;

        SET @firma =
            '<hr style="border: 0; border-top: 1px solid #ddd; margin: 18px 0 10px 0;" />' +
            '<p style="font-size: 14px; margin: 0 0 10px 0;">' +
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
            '<p style="color: green; font-size: 11px; margin: 0 0 8px 0;">' +
                'Antes de imprimir, piense en el medio ambiente.' +
            '</p>' +
            '<p style="font-size: 10px; color: #666; margin: 0;">' +
                'Si usted no es destinatario y recibió este correo por error agradeceremos que proceda a borrarlo. ' +
                'Por favor no copie, use ni divulgue su contenido. If you are not the intended recipient and receive this e-mail in error, please delete it. ' +
                'Please do not copy, use or disclose its contents.' +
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
                    WHERE TU.Usuario = @UsuarioHistorial
                        AND NULLIF(LTRIM(RTRIM(TU.Correo)), '') IS NOT NULL

                    UNION ALL

                    SELECT
                        I.Usuario,
                        LTRIM(RTRIM(TU.Correo)) AS Correo
                    FROM @Involucrados I
                    INNER JOIN dbo.TS_USUARIO TU WITH (NOLOCK)
                        ON TU.Usuario = I.Usuario
                    WHERE I.Usuario <> @UsuarioHistorial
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
        -- SET @oculta = 'mzuniga@cesel.com.pe';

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

        SELECT
            IdTarea,
			CodigoTarea,
            Titulo,
            Descripcion,
            FechaVencimiento,
            UsuarioCreador,
            Estado,
            FechaCreacion,
            FechaModificacion
        FROM dbo.TRACKIT_Tareas
        WHERE IdTarea = @PidTarea;

        SELECT
            IdTareaInvolucrado,
            IdTarea,
            Usuario,
            FechaAsignacion
        FROM dbo.TRACKIT_TareaInvolucrados
        WHERE IdTarea = @PidTarea
        ORDER BY IdTareaInvolucrado;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
