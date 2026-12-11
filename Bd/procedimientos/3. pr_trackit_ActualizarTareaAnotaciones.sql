USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_ActualizarTareaAnotaciones]    Script Date: 10/12/2026 07:58:38 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER PROCEDURE [dbo].[pr_trackit_ActualizarTareaAnotaciones]
    @PidTarea INT,
    @PusuarioAutor VARCHAR(100),
    @Pcomentario NVARCHAR(MAX),
    @PesComentarioCierre BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS
        (
            SELECT 1
            FROM dbo.TRACKIT_Tareas
            WHERE IdTarea = @PidTarea
        )
            THROW 50022, 'No existe una tarea con el Id indicado.', 1;

        DECLARE @EstadoAnterior VARCHAR(20);

        SELECT @EstadoAnterior = Estado
        FROM dbo.TRACKIT_Tareas
        WHERE IdTarea = @PidTarea;

        DECLARE @IdAnotacion INT;

        INSERT INTO dbo.TRACKIT_TareaAnotaciones
        (
            IdTarea,
            UsuarioAutor,
            Comentario,
            EsComentarioCierre
        )
        VALUES
        (
            @PidTarea,
            LTRIM(RTRIM(@PusuarioAutor)),
            LTRIM(RTRIM(@Pcomentario)),
            ISNULL(@PesComentarioCierre, 0)
        );

        SET @IdAnotacion = CONVERT(INT, SCOPE_IDENTITY());

        INSERT INTO dbo.TRACKIT_TareaHistorial
        (
            IdTarea,
            TipoEvento,
            Usuario,
            Descripcion,
            EstadoAnterior,
            EstadoNuevo,
            IdAnotacion,
            CampoModificado,
            ValorAnterior,
            ValorNuevo
        )
        VALUES
        (
            @PidTarea,
            'ANOTACION AGREGADA',
            LTRIM(RTRIM(@PusuarioAutor)),
            'Anotación agregada',
            @EstadoAnterior,
            @EstadoAnterior,
            @IdAnotacion,
            'Anotacion',
            NULL,
            LTRIM(RTRIM(@Pcomentario))
        );

        -- Marca la tarea como cerrada cuando la anotacion es de cierre.
        IF ISNULL(@PesComentarioCierre, 0) = 1
        BEGIN
            UPDATE dbo.TRACKIT_Tareas
            SET FechaCierre = GETDATE(),
                UsuarioCierre = LTRIM(RTRIM(@PusuarioAutor)),
                Estado = 'Completada'
            WHERE IdTarea = @PidTarea;

            INSERT INTO dbo.TRACKIT_TareaHistorial
            (
                IdTarea,
                TipoEvento,
                Usuario,
                Descripcion,
                EstadoAnterior,
                EstadoNuevo,
                IdAnotacion,
                CampoModificado,
                ValorAnterior,
                ValorNuevo
            )
            VALUES
            (
                @PidTarea,
                'TAREA COMPLETADA',
                LTRIM(RTRIM(@PusuarioAutor)),
                N'Tarea completada.',
                @EstadoAnterior,
                'Completada',
                @IdAnotacion,
                'Estado',
                @EstadoAnterior,
                'Completada'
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
        DECLARE @usuarioCreador VARCHAR(100);

        DECLARE @nombreUsuarioNueva NVARCHAR(200);
        DECLARE @comentarioNueva NVARCHAR(MAX);
        DECLARE @comentarioNuevaHtml NVARCHAR(MAX);
        DECLARE @fechaNueva DATETIME2(0);
        DECLARE @esComentarioCierreNueva BIT;
        DECLARE @nuevaAnotacionHtml NVARCHAR(MAX);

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
            @nombreUsuarioNueva = COALESCE(NULLIF(TU.NombreCompleto, ''), TA.UsuarioAutor),
            @comentarioNueva = ISNULL(TA.Comentario, ''),
            @fechaNueva = TA.FechaCreacion,
            @esComentarioCierreNueva = TA.EsComentarioCierre
        FROM dbo.TRACKIT_TareaAnotaciones TA WITH (NOLOCK)
        LEFT JOIN dbo.TS_USUARIO TU WITH (NOLOCK)
            ON TU.Usuario = TA.UsuarioAutor
        WHERE TA.IdAnotacion = @IdAnotacion;

        SELECT TOP (1)
            @usuarioCreador = UsuarioCreador,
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
            ),
            CHAR(13) + CHAR(10),
            '<br />'
        );

        SET @descripcionHtml = REPLACE
        (
            REPLACE(@descripcionHtml, CHAR(10), '<br />'),
            '<p>',
            '<p style="margin: 6px 0;">'
        );

        SET @descripcionHtml = REPLACE
        (
            @descripcionHtml,
            '<P>',
            '<p style="margin: 6px 0;">'
        );

        SET @comentarioNuevaHtml = REPLACE
        (
            REPLACE
            (
                REPLACE
                (
                    REPLACE
                    (
                        @comentarioNueva,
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
        );

        SET @comentarioNuevaHtml = REPLACE
        (
            REPLACE(@comentarioNuevaHtml, CHAR(10), '<br />'),
            '<p>',
            '<p style="margin: 6px 0;">'
        );

        SET @comentarioNuevaHtml = REPLACE
        (
            @comentarioNuevaHtml,
            '<P>',
            '<p style="margin: 6px 0;">'
        );

        SET @asunto = 'Tarea: ' + ISNULL(@titulo, '');
        SET @urlTarea = 'http://bdserver01/TrackIT/tareas/' +
            CONVERT(VARCHAR(20), @PidTarea);

        SET @nuevaAnotacionHtml =
            '<div style="margin-bottom: 14px;">' +
            '<p style="font-size: 14px; margin: 0 0 6px 0;">' +
                ISNULL(FORMAT(@fechaNueva, 'dd/MM/yyyy hh:mm tt'), '') +
                ' - ' + ISNULL(@nombreUsuarioNueva, '') +
            '</p>' +
            '<div style="font-size: 14px; margin: 0 0 0 14px;">' +
                ISNULL(@comentarioNuevaHtml, '') +
            '</div>' +
            '</div>';

        SET @nuevaAnotacionHtml = ISNULL
        (
            NULLIF(@nuevaAnotacionHtml, ''),
            '<p style="font-size: 14px; margin: 0 0 10px 0;">No se pudo obtener la nueva anotación.</p>'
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
                    ISNULL(FORMAT(TA.FechaCreacion, 'dd/MM/yyyy hh:mm tt'), '') +
                    ' - ' +
                    COALESCE(NULLIF(TU.NombreCompleto, ''), TA.UsuarioAutor) +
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
                CASE
                    WHEN @esComentarioCierreNueva = 1 THEN
                        'La tarea ha sido cerrada en el sistema TrackIT.'
                    ELSE
                        'Se ha agregado una nueva anotación a la siguiente tarea en el sistema TrackIT.'
                END +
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
            '<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>' +
                CASE
                    WHEN @esComentarioCierreNueva = 1 THEN 'Comentario de cierre'
                    ELSE 'Nueva anotación'
                END +
            '</strong></p>' +
            @nuevaAnotacionHtml +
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
                    WHERE TU.Usuario = @usuarioCreador
                        AND NULLIF(LTRIM(RTRIM(TU.Correo)), '') IS NOT NULL

                    UNION ALL

                    SELECT
                        TI.Usuario,
                        LTRIM(RTRIM(TU.Correo)) AS Correo
                    FROM dbo.TRACKIT_TareaInvolucrados TI WITH (NOLOCK)
                    INNER JOIN dbo.TS_USUARIO TU WITH (NOLOCK)
                        ON TU.Usuario = TI.Usuario
                    WHERE TI.IdTarea = @PidTarea
                        AND TI.Usuario <> @usuarioCreador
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
            IdAnotacion,
            IdTarea,
            UsuarioAutor,
            Comentario,
            EsComentarioCierre,
            FechaCreacion
        FROM dbo.TRACKIT_TareaAnotaciones
        WHERE IdAnotacion = @IdAnotacion;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;
END;
