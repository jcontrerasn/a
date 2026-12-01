using System;
using System.Configuration;
using System.DirectoryServices.AccountManagement;

namespace TrackIT_backend.Services
{
    public class AutenticacionService
    {
        public bool ValidarCredenciales(string usuario, string password)
        {
            if (string.IsNullOrWhiteSpace(usuario)
                || string.IsNullOrWhiteSpace(password))
            {
                return false;
            }

            var dominio = ConfigurationManager.AppSettings[
                "ActiveDirectoryDomain"];
            var usuarioParaValidar = NormalizarUsuario(usuario);

            using (var contexto = string.IsNullOrWhiteSpace(dominio)
                ? new PrincipalContext(ContextType.Domain)
                : new PrincipalContext(ContextType.Domain, dominio))
            {
                return contexto.ValidateCredentials(
                    usuarioParaValidar,
                    password,
                    ContextOptions.Negotiate);
            }
        }

        public string NormalizarUsuario(string usuario)
        {
            var valor = usuario == null ? null : usuario.Trim();

            if (string.IsNullOrWhiteSpace(valor))
            {
                return valor;
            }

            var separadorDominio = valor.LastIndexOf('\\');

            return separadorDominio >= 0
                ? valor.Substring(separadorDominio + 1)
                : valor;
        }
    }
}
