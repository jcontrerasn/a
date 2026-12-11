using System;
using System.Collections.Generic;
using System.Configuration;
using System.Linq;
using System.Net;
using System.Threading;
using System.Threading.Tasks;
using System.Web.Http;
using TrackIT_backend.Dtos;
using TrackIT_backend.Hubs;
using TrackIT_backend.Interfaces;
using TrackIT_backend.Repositories;
using TrackIT_backend.Services;

namespace TrackIT_backend.Controllers
{
    [RoutePrefix("api/tareas")]
    [Authorize]
    public class TareasController : ApiController
    {
        private readonly ITareaService tareaService;

        public TareasController()
            : this(CrearServicio())
        {
        }

        public TareasController(ITareaService tareaService)
        {
            this.tareaService = tareaService;
        }

        // PUT api/tareas/{idTarea}
        [HttpPut]
        [Route("{idTarea:int}")]
        public async Task<IHttpActionResult> Actualizar(
            int idTarea,
            ActualizarTareaRequestDto request,
            CancellationToken cancellationToken)
        {
            try
            {
                var tareaAnterior = await tareaService.ObtenerDetallePorIdAsync(
                    idTarea, cancellationToken);

                var tarea = await tareaService.ActualizarAsync(
                    idTarea, request, cancellationToken);

                if (tarea == null)
                {
                    return Content(HttpStatusCode.NotFound, new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.NotFound,
                        Message = "No se encontró la tarea indicada.",
                        Data = null
                    });
                }

                TareaHub.NotificarTareaActualizada(
                    tarea,
                    "actualizada",
                    ObtenerUsuariosDeDetalle(tareaAnterior));

                return Ok(new ApiResponse<TareaResponseDto>
                {
                    Status = (int)HttpStatusCode.OK,
                    Message = "Tarea actualizada correctamente.",
                    Data = tarea
                });
            }
            catch (ArgumentException exception)
            {
                return Content(HttpStatusCode.BadRequest, new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.BadRequest,
                    Message = exception.Message,
                    Data = null
                });
            }
        }

        // DELETE api/tareas/{idTarea}?usuario={usuario}
        [HttpDelete]
        [Route("{idTarea:int}")]
        public async Task<IHttpActionResult> Eliminar(
            int idTarea,
            string usuario,
            CancellationToken cancellationToken)
        {
            try
            {
                var tarea = await tareaService.ObtenerDetallePorIdAsync(
                    idTarea, cancellationToken);

                var eliminado = await tareaService.EliminarAsync(
                    idTarea, usuario, cancellationToken);

                if (!eliminado)
                {
                    return Content(HttpStatusCode.NotFound, new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.NotFound,
                        Message = "No se encontró la tarea o el usuario no es su creador.",
                        Data = null
                    });
                }

                TareaHub.NotificarTareaEliminada(
                    idTarea,
                    ObtenerUsuariosDeDetalle(tarea));

                return Ok(new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.OK,
                    Message = "Tarea eliminada correctamente.",
                    Data = null
                });
            }
            catch (ArgumentException exception)
            {
                return Content(HttpStatusCode.BadRequest, new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.BadRequest,
                    Message = exception.Message,
                    Data = null
                });
            }
        }

        // GET api/tareas/{idTarea}
        [HttpGet]
        [Route("{idTarea:int}")]
        public async Task<IHttpActionResult> ObtenerPorId(
            int idTarea,
            CancellationToken cancellationToken)
        {
            if (idTarea <= 0)
            {
                return Content(HttpStatusCode.BadRequest, new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.BadRequest,
                    Message = "El Id de la tarea debe ser mayor que cero.",
                    Data = null
                });
            }

            var tarea = await tareaService.ObtenerDetallePorIdAsync(
                idTarea, cancellationToken);

            if (tarea == null)
            {
                return Content(HttpStatusCode.NotFound, new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.NotFound,
                    Message = "No se encontró la tarea indicada.",
                    Data = null
                });
            }

            return Ok(new ApiResponse<TareaDetalleResponseDto>
            {
                Status = (int)HttpStatusCode.OK,
                Message = "Detalle de la tarea obtenido correctamente.",
                Data = tarea
            });
        }

        // GET api/tareas/{idTarea}/historial
        [HttpGet]
        [Route("{idTarea:int}/historial")]
        public async Task<IHttpActionResult> ObtenerHistorial(
            int idTarea,
            CancellationToken cancellationToken)
        {
            if (idTarea <= 0)
            {
                return Content(HttpStatusCode.BadRequest, new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.BadRequest,
                    Message = "El Id de la tarea debe ser mayor que cero.",
                    Data = null
                });
            }

            var historial = await tareaService.ObtenerHistorialAsync(
                idTarea, cancellationToken);

            if (historial == null)
            {
                return Content(HttpStatusCode.NotFound, new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.NotFound,
                    Message = "No se encontró la tarea indicada.",
                    Data = null
                });
            }

            return Ok(new ApiResponse<List<HistorialTareaResponseDto>>
            {
                Status = (int)HttpStatusCode.OK,
                Message = "Historial de la tarea obtenido correctamente.",
                Data = historial
            });
        }

        // POST api/tareas/{idTarea}/anotaciones
        [HttpPost]
        [Route("{idTarea:int}/anotaciones")]
        public async Task<IHttpActionResult> CrearAnotacion(
            int idTarea,
            CrearAnotacionTareaRequestDto request,
            CancellationToken cancellationToken)
        {
            try
            {
                var anotacion = await tareaService.CrearAnotacionAsync(
                    idTarea, request, cancellationToken);

                if (anotacion == null)
                {
                    return Content(HttpStatusCode.NotFound, new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.NotFound,
                        Message = "No se encontró la tarea indicada.",
                        Data = null
                    });
                }

                TareaHub.NotificarAnotacionAgregada(anotacion);

                return Content(HttpStatusCode.Created,
                    new ApiResponse<AnotacionTareaResponseDto>
                    {
                        Status = (int)HttpStatusCode.Created,
                        Message = "Anotación creada correctamente.",
                        Data = anotacion
                    });
            }
            catch (ArgumentException exception)
            {
                return Content(HttpStatusCode.BadRequest, new ApiResponse<object>
                {
                    Status = (int)HttpStatusCode.BadRequest,
                    Message = exception.Message,
                    Data = null
                });
            }
        }

        // POST api/tareas
        [HttpPost]
        [Route("")]
        public async Task<IHttpActionResult> Crear(
            CrearTareaRequestDto request,
            CancellationToken cancellationToken)
        {
            try
            {
                var tarea = await tareaService.CrearAsync(
                    request,
                    cancellationToken);

                TareaHub.NotificarTareaActualizada(tarea, "creada");

                return Content(HttpStatusCode.Created,
                    new ApiResponse<TareaResponseDto>
                    {
                        Status = (int)HttpStatusCode.Created,
                        Message = "Tarea registrada correctamente.",
                        Data = tarea
                    });
            }
            catch (ArgumentException exception)
            {
                return Content(HttpStatusCode.BadRequest,
                    new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.BadRequest,
                        Message = exception.Message,
                        Data = null
                    });
            }
        }

        // POST api/tareas/listar-por-flag
        [HttpPost]
        [Route("listar-por-flag")]
        public async Task<IHttpActionResult> ObtenerPorFlag(
            ListarTareasFlagRequestDto request,
            CancellationToken cancellationToken)
        {
            try
            {
                var tareas = await tareaService.ObtenerPorFlagAsync(
                    request,
                    cancellationToken);

                return Ok(new ApiResponse<List<TareaResponseDto>>
                {
                    Status = (int)HttpStatusCode.OK,
                    Message = tareas.Count == 0
                        ? "No se encontraron tareas para el filtro indicado."
                        : "Tareas obtenidas correctamente.",
                    Data = tareas
                });
            }
            catch (ArgumentException exception)
            {
                return Content(HttpStatusCode.BadRequest,
                    new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.BadRequest,
                        Message = exception.Message,
                        Data = null
                    });
            }
        }

        private static ITareaService CrearServicio()
        {
            var connection = ConfigurationManager.ConnectionStrings["SgtaConnection"];

            if (connection == null)
            {
                throw new ConfigurationErrorsException(
                    "No se configuró ConnectionStrings:SgtaConnection.");
            }

            return new TareaService(
                new SqlTareaRepository(connection.ConnectionString));
        }

        private static IEnumerable<string> ObtenerUsuariosDeDetalle(
            TareaDetalleResponseDto tarea)
        {
            if (tarea == null)
            {
                return new List<string>();
            }

            var usuarios = new List<string>();

            if (!string.IsNullOrWhiteSpace(tarea.UsuarioCreador))
            {
                usuarios.Add(tarea.UsuarioCreador);
            }

            if (tarea.UsuariosAsignados != null)
            {
                usuarios.AddRange(tarea.UsuariosAsignados
                    .Where(usuario => usuario != null)
                    .Select(usuario => usuario.Usuario));
            }

            return usuarios;
        }
    }
}
