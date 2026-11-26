CREATE TABLE dbo.TRACKIT_AlertaDestinatarios
(
    IdDestinatario INT IDENTITY(1,1) NOT NULL PRIMARY KEY,

    IdAlerta INT NOT NULL,

    Usuario VARCHAR(100) NULL,

    Correo VARCHAR(250) NOT NULL,

    TipoDestinatario VARCHAR(10) NOT NULL,

    EstadoEnvio VARCHAR(20) NOT NULL
        DEFAULT 'PENDIENTE',

    FechaEncolada DATETIME2(0) NULL,
    
    ErrorDetalle NVARCHAR(2000) NULL,

    CONSTRAINT FK_TRACKIT_AlertaDestinatarios_TRACKIT_Alertas
        FOREIGN KEY (IdAlerta)
        REFERENCES dbo.TRACKIT_Alertas (IdAlerta)
);
