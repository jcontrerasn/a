CREATE TABLE dbo.TRACKIT_TareaHistorial
(
    IdHistorial INT IDENTITY(1,1) NOT NULL PRIMARY KEY,

    IdTarea INT NOT NULL,

    TipoEvento VARCHAR(40) NOT NULL,

    Usuario VARCHAR(100) NOT NULL,

    FechaEvento DATETIME2(0) NOT NULL
        DEFAULT GETDATE(),

    Descripcion NVARCHAR(MAX) NULL,

    EstadoAnterior NVARCHAR(20) NULL,

    EstadoNuevo NVARCHAR(20) NULL,

    IdAnotacion INT NULL,

    CampoModificado VARCHAR(50) NULL,

    ValorAnterior NVARCHAR(MAX) NULL,
    
    ValorNuevo NVARCHAR(MAX) NULL,

    CONSTRAINT FK_TRACKIT_TareaHistorial_TRACKIT_Tareas
        FOREIGN KEY (IdTarea)
        REFERENCES dbo.TRACKIT_Tareas (IdTarea)
);
