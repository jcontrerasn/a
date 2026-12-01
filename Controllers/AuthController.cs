using System;
using System.Configuration;
using System.DirectoryServices.AccountManagement;
using System.Net;
using System.Web.Http;
using System.Web.Security;
using TrackIT_backend.Dtos;
using TrackIT_backend.Services;

namespace TrackIT_backend.Controllers
{
    [RoutePrefix("api/auth")]
    public class AuthController : ApiController
    {
        private readonly AutenticacionService autenticacionService;

        public AuthController()
            : this(new AutenticacionService())
        {
        }

        public AuthController(AutenticacionService autenticacionService)
        {
            this.autenticacionService = autenticacionService;
        }

        // POST api/auth/login
        [HttpPost]
        [AllowAnonymous]
        [Route("login")]
        public IHttpActionResult Login(LoginRequestDto request)
        {
            if (request == null
                || string.IsNullOrWhiteSpace(request.Usuario)
                || string.IsNullOrWhiteSpace(request.Password))
            {
                return Content(HttpStatusCode.BadRequest,
                    new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.BadRequest,
                        Message = "El usuario y la contraseña son obligatorios.",
                        Data = null
                    });
            }

            try
            {
                var usuario = request.Usuario.Trim();
                var credencialesValidas = autenticacionService
                    .ValidarCredenciales(usuario, request.Password);

                if (!credencialesValidas)
                {
                    return Content(HttpStatusCode.Unauthorized,
                        new ApiResponse<object>
                        {
                            Status = (int)HttpStatusCode.Unauthorized,
                            Message = "El usuario o la contraseña no son válidos.",
                            Data = null
                        });
                }

                FormsAuthentication.SetAuthCookie(usuario, false);

                return Ok(new ApiResponse<LoginResponseDto>
                {
                    Status = (int)HttpStatusCode.OK,
                    Message = "Autenticación correcta.",
                    Data = new LoginResponseDto
                    {
                        Usuario = usuario,
                        Nombre = usuario
                    }
                });
            }
            catch (PrincipalServerDownException)
            {
                return Content(HttpStatusCode.ServiceUnavailable,
                    new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.ServiceUnavailable,
                        Message = "No se pudo conectar con Active Directory.",
                        Data = null
                    });
            }
            catch (PrincipalException)
            {
                return Content(HttpStatusCode.ServiceUnavailable,
                    new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.ServiceUnavailable,
                        Message = "No se pudo validar el usuario en Active Directory.",
                        Data = null
                    });
            }
            catch (ConfigurationErrorsException)
            {
                return Content(HttpStatusCode.InternalServerError,
                    new ApiResponse<object>
                    {
                        Status = (int)HttpStatusCode.InternalServerError,
                        Message = "La configuración de Active Directory no es válida.",
                        Data = null
                    });
            }
        }
    }
}
