using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using TrackIT_backend.Dtos;
using TrackIT_backend.Interfaces;

namespace TrackIT_backend.Services
{
    public class ParametroService : IParametroService
    {
        private readonly IParametroRepository repository;

        public ParametroService(IParametroRepository repository)
        {
            this.repository = repository;
        }

        public async Task<List<ParametroResponseDto>> ObtenerPorTipoAsync(
            string tipoParametro,
            CancellationToken cancellationToken)
        {
            if (string.IsNullOrWhiteSpace(tipoParametro))
            {
                throw new ArgumentException(
                    "El tipo de parámetro es obligatorio.",
                    "tipoParametro");
            }

            var parametros = await repository.ObtenerPorTipoAsync(
                tipoParametro.Trim(),
                cancellationToken);

            return parametros.Select(parametro => new ParametroResponseDto
            {
                Id = parametro.Id,
                Tipo = parametro.Tipo,
                ValorTexto = parametro.ValorTexto,
                ValorNumero = parametro.ValorNumero,
                ValorTexto2 = parametro.ValorTexto2,
                Estado = parametro.Estado,
                ValorTexto3 = parametro.ValorTexto3
            }).ToList();
        }
    }
}
