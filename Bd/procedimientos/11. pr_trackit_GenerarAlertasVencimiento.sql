USE [SM_PRUEBA]
GO
/****** Object:  StoredProcedure [dbo].[pr_trackit_GenerarAlertasVencimiento]    Script Date: 7/12/2026 17:02:52 ******/
SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER PROCEDURE [dbo].[pr_trackit_GenerarAlertasVencimiento]
    @PFechaSimulacion DATE = NULL,
    @PIdTarea INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Hoy DATE = ISNULL(
        @PFechaSimulacion,
        CONVERT(DATE, GETDATE())
    );
    DECLARE @IdTarea INT;
    DECLARE @TituloTarea NVARCHAR(120);
    DECLARE @Descripcion NVARCHAR(MAX);
    DECLARE @FechaVencimiento DATE;
    DECLARE @FechaCreacionTarea DATE;
    DECLARE @UsuarioCreador VARCHAR(100);
    DECLARE @DiasRestantes INT;
    DECLARE @DiasAlerta INT;
    DECLARE @TipoAlerta VARCHAR(40);
    DECLARE @IdAlerta INT;
    DECLARE @Omitir BIT;
    DECLARE @EstadoAlerta VARCHAR(20);
    DECLARE @ErrorDetalle NVARCHAR(2000);
    DECLARE @email NVARCHAR(MAX);
    DECLARE @copia NVARCHAR(MAX);
    DECLARE @oculta NVARCHAR(MAX);
    DECLARE @asunto NVARCHAR(250);
    DECLARE @cadena NVARCHAR(MAX);
    DECLARE @DescripcionHtml NVARCHAR(MAX);
    DECLARE @Anotaciones NVARCHAR(MAX);
    DECLARE @CantidadAnotaciones INT;
    DECLARE @UrlTarea NVARCHAR(500);
    DECLARE @MensajeVencimiento NVARCHAR(200);
    DECLARE @ProfileMail VARCHAR(50);
    DECLARE @AlertasRevisadas INT = 0;
    DECLARE @AlertasEnviadas INT = 0;
    DECLARE @AlertasConError INT = 0;

    DECLARE @Destinatarios TABLE
    (
        Usuario VARCHAR(100) NOT NULL,
        Correo VARCHAR(250) NOT NULL,
        TipoDestinatario VARCHAR(10) NOT NULL,
        PRIMARY KEY (Usuario, TipoDestinatario)
    );

    DECLARE @AlertasProgramadas TABLE
    (
        DiasAntes INT NOT NULL PRIMARY KEY,
        TipoAlerta VARCHAR(40) NOT NULL
    );

    INSERT INTO @AlertasProgramadas
    (
        DiasAntes,
        TipoAlerta
    )
    VALUES
        (28, 'VENCIMIENTO_28_DIAS'),
        (21, 'VENCIMIENTO_21_DIAS'),
        (14, 'VENCIMIENTO_14_DIAS'),
        (7, 'VENCIMIENTO_7_DIAS'),
        (5, 'VENCIMIENTO_5_DIAS'),
        (4, 'VENCIMIENTO_4_DIAS'),
        (3, 'VENCIMIENTO_3_DIAS'),
        (2, 'VENCIMIENTO_2_DIAS'),
        (1, 'VENCIMIENTO_1_DIA'),
        (0, 'VENCIMIENTO_HOY');

    SELECT TOP (1)
        @ProfileMail = ValorTexto
    FROM dbo.SM_PARAMETRO WITH (NOLOCK)
    WHERE tipo = 'ProfileMail';

    DECLARE CurTareas CURSOR LOCAL FAST_FORWARD FOR
        SELECT
            T.IdTarea,
            T.Titulo,
            T.Descripcion,
            T.FechaVencimiento,
            CONVERT(DATE, T.FechaCreacion),
            T.UsuarioCreador,
            DATEDIFF(DAY, @Hoy, T.FechaVencimiento) AS DiasRestantes,
            AP.DiasAntes,
            AP.TipoAlerta
        FROM dbo.TRACKIT_Tareas T WITH (NOLOCK)
        CROSS JOIN @AlertasProgramadas AP
        WHERE ISNULL(T.Estado, '') NOT IN ('Eliminada', 'Completada')
            AND (@PIdTarea IS NULL OR T.IdTarea = @PIdTarea)
            AND DATEDIFF(DAY, @Hoy, T.FechaVencimiento) BETWEEN 0 AND 28
            AND DATEDIFF(DAY, @Hoy, T.FechaVencimiento) <= AP.DiasAntes
            AND CONVERT(DATE, T.FechaCreacion) <=
                DATEADD(DAY, -AP.DiasAntes, T.FechaVencimiento);

    OPEN CurTareas;

    FETCH NEXT FROM CurTareas INTO
        @IdTarea,
        @TituloTarea,
        @Descripcion,
        @FechaVencimiento,
        @FechaCreacionTarea,
        @UsuarioCreador,
        @DiasRestantes,
        @DiasAlerta,
        @TipoAlerta;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @asunto = N'Alerta de vencimiento: ' + ISNULL(@TituloTarea, N'');
        SET @Omitir = 0;
        SET @IdAlerta = NULL;
        SET @EstadoAlerta = NULL;

        BEGIN TRY
            BEGIN TRANSACTION;

            SELECT TOP (1)
                @IdAlerta = A.IdAlerta,
                @EstadoAlerta = A.EstadoEnvio
            FROM dbo.TRACKIT_Alertas A WITH (UPDLOCK, HOLDLOCK)
            WHERE A.IdTarea = @IdTarea
                AND A.TipoAlerta = @TipoAlerta
            ORDER BY A.IdAlerta DESC;

            IF @IdAlerta IS NOT NULL
                AND @EstadoAlerta IN ('ENVIADO', 'ENCOLADA')
            BEGIN
                SET @Omitir = 1;
            END
            ELSE
            BEGIN
                IF @IdAlerta IS NULL
                BEGIN
                    INSERT INTO dbo.TRACKIT_Alertas
                    (
                        IdTarea,
                        TipoAlerta,
                        TituloTarea,
                        Asunto,
                        UsuarioCreador,
                        EstadoEnvio
                    )
                    VALUES
                    (
                        @IdTarea,
                        @TipoAlerta,
                        @TituloTarea,
                        @asunto,
                        @UsuarioCreador,
                        'PENDIENTE'
                    );

                    SET @IdAlerta = CONVERT(INT, SCOPE_IDENTITY());
                END
                ELSE
                BEGIN
                    UPDATE dbo.TRACKIT_Alertas
                    SET TituloTarea = @TituloTarea,
                        Asunto = @asunto,
                        UsuarioCreador = @UsuarioCreador,
                        EstadoEnvio = 'PENDIENTE',
                        FechaEncolada = NULL,
                        ErrorDetalle = NULL
                    WHERE IdAlerta = @IdAlerta;

                    DELETE FROM dbo.TRACKIT_AlertaDestinatarios
                    WHERE IdAlerta = @IdAlerta;
                END;
            END;

            COMMIT TRANSACTION;
        END TRY
        BEGIN CATCH
            IF XACT_STATE() <> 0
                ROLLBACK TRANSACTION;

            SET @AlertasConError = @AlertasConError + 1;
            SET @AlertasRevisadas = @AlertasRevisadas + 1;

            FETCH NEXT FROM CurTareas INTO
                @IdTarea,
                @TituloTarea,
                @Descripcion,
                @FechaVencimiento,
                @FechaCreacionTarea,
                @UsuarioCreador,
                @DiasRestantes,
                @DiasAlerta,
                @TipoAlerta;

            CONTINUE;
        END CATCH;

        IF @Omitir = 1
        BEGIN
            SET @AlertasRevisadas = @AlertasRevisadas + 1;

            FETCH NEXT FROM CurTareas INTO
                @IdTarea,
                @TituloTarea,
                @Descripcion,
                @FechaVencimiento,
                @FechaCreacionTarea,
                @UsuarioCreador,
                @DiasRestantes,
                @DiasAlerta,
                @TipoAlerta;

            CONTINUE;
        END;

        DELETE FROM @Destinatarios;
        SET @email = NULL;
        SET @copia = NULL;
        SET @oculta = NULL;

        INSERT INTO @Destinatarios
        (
            Usuario,
            Correo,
            TipoDestinatario
        )
        SELECT TOP (1)
            TU.Usuario,
            LTRIM(RTRIM(TU.Correo)),
            'PARA'
        FROM dbo.TS_USUARIO TU WITH (NOLOCK)
        WHERE TU.Usuario = @UsuarioCreador
            AND NULLIF(LTRIM(RTRIM(TU.Correo)), '') IS NOT NULL;

        INSERT INTO @Destinatarios
        (
            Usuario,
            Correo,
            TipoDestinatario
        )
        SELECT
            TI.Usuario,
            MAX(LTRIM(RTRIM(TU.Correo))),
            'PARA'
        FROM dbo.TRACKIT_TareaInvolucrados TI WITH (NOLOCK)
        INNER JOIN dbo.TS_USUARIO TU WITH (NOLOCK)
            ON TU.Usuario = TI.Usuario
        WHERE TI.IdTarea = @IdTarea
            AND TI.Usuario <> @UsuarioCreador
            AND NULLIF(LTRIM(RTRIM(TU.Correo)), '') IS NOT NULL
        GROUP BY TI.Usuario;

        SELECT @email = STUFF
        (
            (
                SELECT ';' + D.Correo
                FROM @Destinatarios D
                WHERE D.TipoDestinatario = 'PARA'
                ORDER BY D.Correo
                FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)'),
            1,
            1,
            ''
        );

        SET @copia = NULL;
        SET @oculta = NULL;

        -- Prueba
        -- SET @email = 'jcontrerasn@cesel.com.pe';
        -- SET @copia = '';
        -- SET @oculta = '';

        -- DELETE FROM @Destinatarios;

        -- INSERT INTO @Destinatarios
        -- (
        --     Usuario,
        --     Correo,
        --     TipoDestinatario
        -- )
        -- VALUES
        -- (
        --     NULL,
        --     @email,
        --     'PARA'
        -- );

        -- SET @email = 'jcontrerasn@cesel.com.pe';

        INSERT INTO dbo.TRACKIT_AlertaDestinatarios
        (
            IdAlerta,
            Usuario,
            Correo,
            TipoDestinatario,
            EstadoEnvio
        )
        SELECT
            @IdAlerta,
            D.Usuario,
            D.Correo,
            D.TipoDestinatario,
            'PENDIENTE'
        FROM @Destinatarios D;

        IF NULLIF(@email, '') IS NULL
        BEGIN
            SET @ErrorDetalle = N'El usuario creador no tiene un correo registrado.';

            UPDATE dbo.TRACKIT_Alertas
            SET EstadoEnvio = 'ERROR',
                ErrorDetalle = @ErrorDetalle
            WHERE IdAlerta = @IdAlerta;

            UPDATE dbo.TRACKIT_AlertaDestinatarios
            SET EstadoEnvio = 'ERROR',
                ErrorDetalle = @ErrorDetalle
            WHERE IdAlerta = @IdAlerta;

            SET @AlertasConError = @AlertasConError + 1;
        END
        ELSE
        BEGIN
            IF @DiasAlerta = 28
                SET @MensajeVencimiento = N'Faltan <strong>4 semanas</strong> para el vencimiento de la siguiente tarea.';
            ELSE IF @DiasAlerta = 21
                SET @MensajeVencimiento = N'Faltan <strong>3 semanas</strong> para el vencimiento de la siguiente tarea.';
            ELSE IF @DiasAlerta = 14
                SET @MensajeVencimiento = N'Faltan <strong>2 semanas</strong> para el vencimiento de la siguiente tarea.';
            ELSE IF @DiasAlerta = 7
                SET @MensajeVencimiento = N'Falta <strong>1 semana</strong> para el vencimiento de la siguiente tarea.';
            ELSE IF @DiasRestantes = 0
                SET @MensajeVencimiento = N'La siguiente tarea vence <strong>hoy</strong>.';
            ELSE IF @DiasRestantes = 1
                SET @MensajeVencimiento = N'Falta <strong>1 día</strong> para el vencimiento de la siguiente tarea.';
            ELSE
                SET @MensajeVencimiento = N'Faltan ' +
                    N'<strong>' +
                    CONVERT(NVARCHAR(10), @DiasRestantes) +
                    N' días</strong> para el vencimiento de la siguiente tarea.';

            SET @DescripcionHtml = REPLACE
            (
                REPLACE
                (
                    REPLACE
                    (
                        REPLACE
                        (
                            ISNULL(@Descripcion, N''),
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
            );

            SET @DescripcionHtml = REPLACE
            (
                REPLACE(@DescripcionHtml, CHAR(10), N'<br />'),
                N'<p>',
                N'<p style="margin: 6px 0;">'
            );

            SET @DescripcionHtml = REPLACE
            (
                @DescripcionHtml,
                N'<P>',
                N'<p style="margin: 6px 0;">'
            );

            SELECT @CantidadAnotaciones = COUNT(*)
            FROM dbo.TRACKIT_TareaAnotaciones WITH (NOLOCK)
            WHERE IdTarea = @IdTarea;

            SELECT @Anotaciones =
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
                                ),
                                N'<p>',
                                N'<p style="margin: 6px 0;">'
                            ),
                            N'<P>',
                            N'<p style="margin: 6px 0;">'
                        ) +
                    N'</div>' +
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
                WHERE TA.IdTarea = @IdTarea
                ORDER BY TA.FechaCreacion DESC, TA.IdAnotacion DESC
                FOR XML PATH(''), TYPE
            ).value('.', 'NVARCHAR(MAX)');

            SET @Anotaciones = ISNULL
            (
                NULLIF(@Anotaciones, ''),
                '<p style="font-size: 14px; margin: 0 0 10px 0;">No hay anotaciones registradas.</p>'
            );

            SET @UrlTarea = N'http://bdserver01/TrackIT/tareas/' +
                CONVERT(NVARCHAR(20), @IdTarea);

            SET @cadena =
                N'<div style="font-family: Arial, sans-serif; font-size: 14px; color: #222;">' +
                N'<p style="margin: 0 0 18px 0;">Estimados señores:</p>' +
                N'<p style="margin: 0 0 18px 0;">' +
                    @MensajeVencimiento +
                N'</p>' +
                N'<hr style="border: 0; border-top: 1px solid #ddd; margin: 0 0 10px 0;" />' +
                N'<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>Información de la tarea</strong></p>' +
                N'<p style="font-size: 14px; margin: 0 0 10px 0;"><strong>Título:</strong> ' +
                    ISNULL(@TituloTarea, N'') + N'</p>' +
                N'<p style="font-size: 14px; margin: 0 0 10px 0;"><strong>Fecha de vencimiento:</strong> ' +
                    CONVERT(NVARCHAR(10), @FechaVencimiento, 103) + N'</p>' +
                N'<div style="font-size: 14px; margin: 0 0 6px 0;">' +
                    N'<strong>Descripción:</strong>' +
                N'</div>' +
                N'<div style="font-size: 14px; margin: 0 0 10px 14px; word-wrap: break-word; overflow-wrap: break-word;">' +
                    @DescripcionHtml +
                N'</div>' +
                N'<hr style="border: 0; border-top: 1px solid #ddd; margin: 18px 0 10px 0;" />' +
                N'<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>Historial de anotaciones (' +
                    CONVERT(NVARCHAR(10), @CantidadAnotaciones) + N')</strong></p>' +
                @Anotaciones +
                N'<hr style="border: 0; border-top: 1px solid #ddd; margin: 18px 0 10px 0;" />' +
                N'<p style="font-size: 14px; margin: 0 0 10px 0;">' +
                    N'Para dar seguimiento a su tarea, por favor dar clic en el siguiente enlace: ' +
                    N'<a href="' + @UrlTarea + N'">clic aquí</a>' +
                N'</p>' +
                N'<p style="margin: 24px 0 0 0;">Atentamente,</p>' +
                N'<p style="margin: 0;">' +
                    N'<strong>Gestión y Control de Servicios TI (TrackIT)</strong><br />' +
                    N'Desarrollo GTIC – CESEL S.A.' +
                N'</p>' +
                N'<hr style="border: 0; border-top: 1px solid #ddd; margin: 18px 0 10px 0;" />' +
                N'<p style="font-size: 10px; color: #666; margin: 0 0 8px 0;">' +
                    N'Nota: Esta comunicación ha sido generada automáticamente. Por favor, no responda a este correo. ' +
                    N'Para cualquier consulta, contacte al personal de Desarrollo GTIC o ingrese una solicitud vía SAIR.' +
                N'</p>' +
                N'<p style="font-size: 10px; color: #666; margin: 0 0 8px 0;">' +
                    N'CESEL S.A. – Av. José Gálvez Barrenechea 646, San Isidro, Lima – Perú. ' +
                    N'Teléfono: (51-1) 7055000.' +
                N'</p>' +
                N'<p style="color: green; font-size: 11px; margin: 0 0 8px 0;">' +
                    N'Antes de imprimir, piense en el medio ambiente.' +
                N'</p>' +
                N'<p style="font-size: 10px; color: #666; margin: 0;">' +
                    N'Si usted no es destinatario y recibió este correo por error agradeceremos que proceda a borrarlo. ' +
                    N'Por favor no copie, use ni divulgue su contenido. If you are not the intended recipient and receive this e-mail in error, please delete it. ' +
                    N'Please do not copy, use or disclose its contents.' +
                N'</p>' +
                N'</div>';

            BEGIN TRY
                EXEC msdb.dbo.sp_send_dbmail
                    @profile_name = @ProfileMail,
                    @recipients = @email,
                    @copy_recipients = @copia,
                    @blind_copy_recipients = @oculta,
                    @subject = @asunto,
                    @body = @cadena,
                    @body_format = 'HTML';

                UPDATE dbo.TRACKIT_Alertas
                SET EstadoEnvio = 'ENVIADO',
                    FechaEncolada = GETDATE(),
                    ErrorDetalle = NULL
                WHERE IdAlerta = @IdAlerta;

                UPDATE dbo.TRACKIT_AlertaDestinatarios
                SET EstadoEnvio = 'ENVIADO',
                    FechaEncolada = GETDATE(),
                    ErrorDetalle = NULL
                WHERE IdAlerta = @IdAlerta;

                SET @AlertasEnviadas = @AlertasEnviadas + 1;
            END TRY
            BEGIN CATCH
                SET @ErrorDetalle = LEFT(ERROR_MESSAGE(), 2000);

                UPDATE dbo.TRACKIT_Alertas
                SET EstadoEnvio = 'ERROR',
                    ErrorDetalle = @ErrorDetalle
                WHERE IdAlerta = @IdAlerta;

                UPDATE dbo.TRACKIT_AlertaDestinatarios
                SET EstadoEnvio = 'ERROR',
                    ErrorDetalle = @ErrorDetalle
                WHERE IdAlerta = @IdAlerta;

                SET @AlertasConError = @AlertasConError + 1;
            END CATCH;
        END;

        SET @AlertasRevisadas = @AlertasRevisadas + 1;

        FETCH NEXT FROM CurTareas INTO
            @IdTarea,
            @TituloTarea,
            @Descripcion,
            @FechaVencimiento,
            @FechaCreacionTarea,
            @UsuarioCreador,
            @DiasRestantes,
            @DiasAlerta,
            @TipoAlerta;
    END;

    CLOSE CurTareas;
    DEALLOCATE CurTareas;

END;
