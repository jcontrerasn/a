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

SELECT @cantidadAnotaciones = COUNT(*)
FROM dbo.TRACKIT_TareaAnotaciones WITH (NOLOCK)
WHERE IdTarea = @IdTarea;

SELECT @anotaciones =
(
    SELECT
        '<div style="margin-bottom: 14px;">' +
        '<p style="font-size: 14px; margin: 0 0 6px 0;">' +
            -- '<strong>' +
            ISNULL(
                FORMAT(TA.FechaCreacion, 'dd/MM/yyyy hh:mm tt') +
                    '. - ' +
                    COALESCE(NULLIF(TU.NombreCompleto, ''), TA.UsuarioAutor),
                ''
            ) +
            -- '</strong>' +
        '</p>' +
        '<p style="font-size: 14px; margin: 0;">' +
            ISNULL(CONVERT(NVARCHAR(MAX), TA.Comentario), '') +
        '</p>' +
        CASE
            WHEN TA.EsComentarioCierre = 1 THEN
                '<p style="font-size: 14px; margin: 6px 0 0 0;">' +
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
    '<hr style="border: 0; border-top: 1px solid #ddd; margin: 0 0 10px 0;" />' +
    '<p style="font-size: 16px; margin: 0 0 18px 0;"><strong>Historial de anotaciones (' +
        CONVERT(VARCHAR(10), @cantidadAnotaciones) + ')</strong></p>' +
    @anotaciones;

SET @firma =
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

-- Prueba
SET @email = 'jcontrerasn@cesel.com.pe';
SET @copia = '';
--SET @oculta = 'mzuniga@cesel.com.pe';
SET @oculta = '';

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
