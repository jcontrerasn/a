using System.Collections.Generic;
using System.Configuration;
using System.Net;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Http;
using TrackIT_backend.Dtos;
using TrackIT_backend.Interfaces;
using TrackIT_backend.Repositories;
using TrackIT_backend.Services;

namespace TrackIT_backend.Controllers
{
    [RoutePrefix("api/alertas")]
    [Authorize]
    public class AlertasController : ApiController
    {
        private readonly IAlertaService alertaService;

        public AlertasController()
            : this(CrearServicio())
        {
        }

        public AlertasController(IAlertaService alertaService)
        {
            this.alertaService = alertaService;
        }

        // GET api/alertas/historial
        [HttpGet]
        [Route("historial")]
        public async Task<IHttpActionResult> ObtenerHistorial(
            CancellationToken cancellationToken)
        {
            var alertas = await alertaService.ObtenerHistorialAsync(
                cancellationToken);

            return Ok(new ApiResponse<List<AlertaResponseDto>>
            {
                Status = (int)HttpStatusCode.OK,
                Message = alertas.Count == 0
                    ? "No se encontraron alertas registradas."
                    : "Historial de alertas obtenido correctamente.",
                Data = alertas
            });
        }

        // POST api/alertas/generar-vencimiento
        [HttpPost]
        [Route("generar-vencimiento")]
        public async Task<IHttpActionResult> GenerarAlertasVencimiento(
            GenerarAlertasVencimientoRequestDto request,
            CancellationToken cancellationToken)
        {
            var fechaSimulacion = request == null
                ? (System.DateTime?)null
                : request.Fecha;
            var idTarea = request == null
                ? (int?)null
                : request.IdTarea;

            await alertaService.GenerarAlertasVencimientoAsync(
                fechaSimulacion,
                idTarea,
                cancellationToken);

            return Ok(new ApiResponse<object>
            {
                Status = (int)HttpStatusCode.OK,
                Message = fechaSimulacion.HasValue
                    ? "Alertas de vencimiento generadas usando la fecha de simulación."
                    : "Alertas de vencimiento generadas usando la fecha actual.",
                Data = new
                {
                    fecha = (fechaSimulacion ?? System.DateTime.Now).ToString(
                        "yyyy-MM-dd"),
                    idTarea = idTarea
                }
            });
        }

        private static IAlertaService CrearServicio()
        {
            var connection = ConfigurationManager.ConnectionStrings[
                "SgtaConnection"];

            if (connection == null)
            {
                throw new ConfigurationErrorsException(
                    "No se configuró ConnectionStrings:SgtaConnection.");
            }

            return new AlertaService(
                new SqlAlertaRepository(connection.ConnectionString));
        }
    }
}
