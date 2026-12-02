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