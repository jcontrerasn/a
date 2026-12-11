using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using TrackIT_backend.Dtos;

namespace TrackIT_backend.Interfaces
{
    public interface IParametroService
    {
        Task<List<ParametroResponseDto>> ObtenerPorTipoAsync(
            string tipoParametro,
            CancellationToken cancellationToken);
    }
}
