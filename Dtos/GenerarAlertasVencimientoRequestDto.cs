using System;

namespace TrackIT_backend.Dtos
{
    public class GenerarAlertasVencimientoRequestDto
    {
        public DateTime? Fecha { get; set; }
        public int? IdTarea { get; set; }
    }
}
