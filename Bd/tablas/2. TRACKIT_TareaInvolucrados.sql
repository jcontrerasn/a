CREATE TABLE dbo.TRACKIT_TareaInvolucrados
(
    IdTareaInvolucrado INT IDENTITY(1,1) NOT NULL PRIMARY KEY,

    IdTarea INT NOT NULL,

    Usuario VARCHAR(100) NOT NULL,

    FechaAsignacion DATETIME2(0) NOT NULL
        DEFAULT GETDATE(),

    CONSTRAINT FK_TRACKIT_TareaInvolucrados_TRACKIT_Tareas
        FOREIGN KEY (IdTarea)
        REFERENCES dbo.TRACKIT_Tareas (IdTarea),
    
    CONSTRAINT UQ_TRACKIT_TareaInvolucrados_TRACKIT_Tarea_TRACKIT_Usuario
        UNIQUE (IdTarea, Usuario)
);
