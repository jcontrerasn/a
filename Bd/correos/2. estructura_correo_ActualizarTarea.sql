DECLARE @IdTarea INT = 39;

DECLARE @ProfileMail VARCHAR(50);
SELECT TOP (1)
    @ProfileMail = ValorTexto
FROM dbo.SM_PARAMETRO WITH (NOLOCK)
WHERE tipo = 'ProfileMail';

DECLARE @usuarioCreador VARCHAR(100);
DECLARE @asunto NVARCHAR(250);
DECLARE @titulo NVARCHAR(120);
DECLARE @fechaVencimiento VARCHAR(10);
DECLARE @descripcion NVARCHAR(MAX);
DECLARE @anotaciones NVARCHAR(MAX);
DECLARE @para NVARCHAR(MAX);
DECLARE @copia NVARCHAR(MAX);
DECLARE @tableHTML NVARCHAR(MAX);

SELECT TOP (1)
    @usuarioCreador = TT.UsuarioCreador,
    @para = TU.Correo
FROM dbo.TRACKIT_Tareas TT WITH (NOLOCK)
LEFT JOIN dbo.TS_USUARIO TU WITH (NOLOCK)
    ON TU.Usuario = TT.UsuarioCreador
WHERE TT.IdTarea = @IdTarea;

SELECT @copia = STUFF
(
    (
        SELECT ';' + TU.Correo
        FROM dbo.TRACKIT_TareaInvolucrados TI
        INNER JOIN dbo.TS_USUARIO TU
            ON TI.Usuario = TU.Usuario
        WHERE TI.IdTarea = @IdTarea
            AND TI.Usuario <> ISNULL(@usuarioCreador, '')
            AND TU.Correo IS NOT NULL
        FOR XML PATH(''), TYPE
    ).value('.', 'VARCHAR(MAX)'),
    1,
    1,
    ''
);

SELECT TOP (1)
    @titulo = ISNULL(TT.Titulo, ''),
    @fechaVencimiento = ISNULL(
        CONVERT(VARCHAR(10), TT.FechaVencimiento, 103),
        ''
    ),
    @descripcion = ISNULL(TT.Descripcion, '')
FROM dbo.TRACKIT_Tareas TT WITH (NOLOCK)
WHERE TT.IdTarea = @IdTarea;

SET @asunto = 'Tarea: ' + ISNULL(@titulo, '');

SELECT @anotaciones =
(
    SELECT
        '<tr>' +
        '<td style="text-align: left;"> Usuario: <strong>' +
            ISNULL(TA.UsuarioAutor, '') +
            '</strong> - Fecha: <strong>' +
            ISNULL(
                FORMAT(TA.FechaCreacion, 'dd/MM/yyyy hh:mm tt'),
                ''
            ) +
            '</strong></td>' +
        '</tr>' +
        '<tr>' +
        '<td style="text-align: left;"> Comentario: <strong>' +
            ISNULL(CONVERT(NVARCHAR(MAX), TA.Comentario), '') +
            '</strong></td>' +
        '</tr>' +
        CASE
            WHEN TA.EsComentarioCierre = 1 THEN
                '<tr>' +
                '<td style="text-align: left;"> Es comentario de cierre: <strong>Si</strong></td>' +
                '</tr>'
            ELSE ''
        END +
        '<tr><td><br /></td></tr>'
    FROM dbo.TRACKIT_TareaAnotaciones TA
    WHERE TA.IdTarea = @IdTarea
    ORDER BY TA.FechaCreacion, TA.IdAnotacion
    FOR XML PATH(''), TYPE
).value('.', 'NVARCHAR(MAX)');

SET @anotaciones = ISNULL
(
    NULLIF(@anotaciones, ''),
    '<tr><td style="text-align: left;">No hay anotaciones registradas.</td></tr>'
);

SET @tableHTML = '<table class="tabla" width="100%">' +
    '<tbody>' +
    '<tr><td style="text-align: left;">Estimados Sres.</td></tr>' +
    '<tr><td><br /></td></tr>' +
    '<tr><td style="text-align: left;">Se ha actualizado la siguiente tarea:</td></tr>' +
    '<tr><td style="text-align: left;">Titulo de la tarea: <strong>' +
        ISNULL(@titulo, '') + '</strong></td></tr>' +
    '<tr><td style="text-align: left;">Fecha de vencimiento: <strong>' +
        ISNULL(@fechaVencimiento, '') + '</strong></td></tr>' +
    '<tr><td style="text-align: left;">Descripcion: <strong>' +
        ISNULL(@descripcion, '') + '</strong></td></tr>' +
    '<tr><td><br /></td></tr>' +
    '<tr><td style="text-align: left;">Anotaciones:</td></tr>' +
    @anotaciones +
    '<tr><td><br /></td></tr>' +
    '<tr><td style="text-align: left;">Atte.</td></tr>' +
    '<tr><td style="text-align: left;">Gestion y control de servicios TI (TrackIT)</td></tr>' +
    '</tbody></table>';

IF COALESCE(@para, '') <> ''
BEGIN
    EXEC msdb.dbo.sp_send_dbmail
        @profile_name = @ProfileMail,
        @recipients = @para,
        @copy_recipients = @copia,
        @subject = @asunto,
        @body = @tableHTML,
        @body_format = 'HTML';
END;
