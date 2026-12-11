using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Microsoft.AspNet.SignalR;
using TrackIT_backend.Dtos;

namespace TrackIT_backend.Hubs
{
    [Authorize]
    public class TareaHub : Hub
    {
        public static string Grupo(int idTarea)
        {
            return "tarea-" + idTarea;
        }

        public static string GrupoUsuario(string usuario)
        {
            return "usuario-" + NormalizarUsuario(usuario);
        }

        public Task UnirseAMisTareas()
        {
            return Groups.Add(
                Context.ConnectionId,
                GrupoUsuario(ObtenerUsuarioActual()));
        }

        public Task SalirDeMisTareas()
        {
            return Groups.Remove(
                Context.ConnectionId,
                GrupoUsuario(ObtenerUsuarioActual()));
        }

        public Task UnirseATarea(int idTarea)
        {
            if (idTarea <= 0)
            {
                throw new HubException(
                    "El Id de la tarea debe ser mayor que cero.");
            }

            return Groups.Add(
                Context.ConnectionId,
                Grupo(idTarea));
        }

        public Task SalirDeTarea(int idTarea)
        {
            if (idTarea <= 0)
            {
                throw new HubException(
                    "El Id de la tarea debe ser mayor que cero.");
            }

            return Groups.Remove(
                Context.ConnectionId,
                Grupo(idTarea));
        }

        public static void NotificarAnotacionAgregada(
            AnotacionTareaResponseDto anotacion)
        {
            var context = GlobalHost.ConnectionManager
                .GetHubContext<TareaHub>();

            context.Clients
                .Group(Grupo(anotacion.IdTarea))
                .anotacionAgregada(new
                {
                    idAnotacion = anotacion.IdAnotacion,
                    idTarea = anotacion.IdTarea,
                    usuarioAutor = anotacion.UsuarioAutor,
                    comentario = anotacion.Comentario,
                    esComentarioCierre = anotacion.EsComentarioCierre,
                    fechaCreacion = anotacion.FechaCreacion
                });
        }

        public static void NotificarTareaActualizada(
            TareaResponseDto tarea,
            string tipoEvento,
            IEnumerable<string> usuariosAdicionales = null)
        {
            if (tarea == null)
            {
                return;
            }

            var usuarios = ObtenerUsuariosDeTarea(tarea, usuariosAdicionales);
            var payload = new
            {
                idTarea = tarea.IdTarea,
                tipoEvento = tipoEvento,
                tarea = tarea
            };

            var context = GlobalHost.ConnectionManager
                .GetHubContext<TareaHub>();

            foreach (var usuario in usuarios)
            {
                context.Clients
                    .Group(GrupoUsuario(usuario))
                    .tareaActualizada(payload);
            }

            context.Clients
                .Group(Grupo(tarea.IdTarea))
                .detalleTareaActualizado(payload);
        }

        public static void NotificarTareaEliminada(
            int idTarea,
            IEnumerable<string> usuarios)
        {
            var payload = new
            {
                idTarea = idTarea,
                tipoEvento = "eliminada",
                tarea = (object)null
            };

            var context = GlobalHost.ConnectionManager
                .GetHubContext<TareaHub>();

            foreach (var usuario in usuarios ?? Enumerable.Empty<string>())
            {
                if (string.IsNullOrWhiteSpace(usuario))
                {
                    continue;
                }

                context.Clients
                    .Group(GrupoUsuario(usuario))
                    .tareaActualizada(payload);
            }

            context.Clients
                .Group(Grupo(idTarea))
                .tareaEliminada(payload);
        }

        private string ObtenerUsuarioActual()
        {
            if (Context.User == null
                || Context.User.Identity == null
                || string.IsNullOrWhiteSpace(Context.User.Identity.Name))
            {
                throw new HubException(
                    "No se pudo identificar al usuario autenticado.");
            }

            return Context.User.Identity.Name;
        }

        private static string NormalizarUsuario(string usuario)
        {
            if (string.IsNullOrWhiteSpace(usuario))
            {
                throw new ArgumentException(
                    "El usuario es obligatorio.",
                    "usuario");
            }

            var usuarioNormalizado = usuario.Trim();
            var posicionDominio = usuarioNormalizado.LastIndexOf('\\');

            if (posicionDominio >= 0)
            {
                usuarioNormalizado = usuarioNormalizado.Substring(
                    posicionDominio + 1);
            }

            var posicionArroba = usuarioNormalizado.IndexOf('@');

            if (posicionArroba > 0)
            {
                usuarioNormalizado = usuarioNormalizado.Substring(
                    0,
                    posicionArroba);
            }

            return usuarioNormalizado.Trim().ToUpperInvariant();
        }

        private static IEnumerable<string> ObtenerUsuariosDeTarea(
            TareaResponseDto tarea,
            IEnumerable<string> usuariosAdicionales)
        {
            var usuarios = new List<string>();

            if (!string.IsNullOrWhiteSpace(tarea.UsuarioCreador))
            {
                usuarios.Add(tarea.UsuarioCreador);
            }

            if (tarea.UsuariosInvolucrados != null)
            {
                usuarios.AddRange(tarea.UsuariosInvolucrados);
            }

            if (usuariosAdicionales != null)
            {
                usuarios.AddRange(usuariosAdicionales);
            }

            return usuarios
                .Where(usuario => !string.IsNullOrWhiteSpace(usuario))
                .Select(usuario => usuario.Trim())
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .ToList();
        }
    }
}
