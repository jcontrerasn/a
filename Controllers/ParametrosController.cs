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
    [RoutePrefix("api/parametros")]
    [Authorize]
    public class ParametrosController : ApiController
    {
        private readonly IParametroService parametroService;

        public ParametrosController()
            : this(CrearServicio())
        {
        }

        public ParametrosController(IParametroService parametroService)
        {
            this.parametroService = parametroService;
        }

        // POST api/parametros/obtener-por-tipo
        [HttpPost]
        [Route("obtener-por-tipo")]
        public async Task<IHttpActionResult> ObtenerPorTipo(
            ObtenerParametroPorTipoRequestDto request,
            CancellationToken cancellationToken)
        {
            try
            {
                var parametros = await parametroService.ObtenerPorTipoAsync(
                    request == null ? null : request.TipoParametro,
                    cancellationToken);

                return Ok(new ApiResponse<List<ParametroResponseDto>>
                {
                    Status = (int)HttpStatusCode.OK,
                    Message = parametros.Count == 0
                        ? "No se encontraron parámetros para el tipo indicado."
                        : "Parámetros obtenidos correctamente.",
                    Data = parametros
                });
            }
            catch (System.ArgumentException exception)
            {
                return Content(
                    HttpStatusCode.BadRequest,
                    new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.BadRequest,
                        Message = exception.Message,
                        Data = null
                    });
            }
        }

        private static IParametroService CrearServicio()
        {
            var connection = ConfigurationManager.ConnectionStrings[
                "SgtaConnection"];

            if (connection == null)
            {
                throw new ConfigurationErrorsException(
                    "No se configuró ConnectionStrings:SgtaConnection.");
            }

            return new ParametroService(
                new SqlParametroRepository(connection.ConnectionString));
        }
    }
}
