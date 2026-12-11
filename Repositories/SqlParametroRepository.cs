using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;
using System.Threading;
using System.Threading.Tasks;
using TrackIT_backend.Entities;
using TrackIT_backend.Interfaces;

namespace TrackIT_backend.Repositories
{
    public class SqlParametroRepository : IParametroRepository
    {
        private readonly string connectionString;

        public SqlParametroRepository(string connectionString)
        {
            if (string.IsNullOrWhiteSpace(connectionString))
            {
                throw new ArgumentException(
                    "La cadena de conexión es obligatoria.",
                    "connectionString");
            }

            this.connectionString = connectionString;
        }

        public async Task<List<Parametro>> ObtenerPorTipoAsync(
            string tipoParametro,
            CancellationToken cancellationToken)
        {
            using (var connection = new SqlConnection(connectionString))
            using (var command = new SqlCommand(
                "pr_sm_ObtenerParametroXTipo",
                connection))
            {
                command.CommandType = CommandType.StoredProcedure;
                command.CommandTimeout = 30;
                command.Parameters.Add(
                    "PtipoParametro_n",
                    SqlDbType.VarChar,
                    50).Value = tipoParametro;

                await connection.OpenAsync(cancellationToken);

                using (var reader = await command.ExecuteReaderAsync(
                    cancellationToken))
                {
                    var parametros = new List<Parametro>();

                    while (await reader.ReadAsync(cancellationToken))
                    {
                        parametros.Add(new Parametro
                        {
                            Id = Convert.ToInt32(reader["Id"]),
                            Tipo = LeerTexto(reader, "Tipo"),
                            ValorTexto = LeerTexto(
                                reader,
                                "ValorTexto"),
                            ValorNumero = LeerNumeroNullable(
                                reader,
                                "ValorNumero"),
                            ValorTexto2 = LeerTexto(
                                reader,
                                "ValorTexto2"),
                            Estado = LeerNumeroNullable(
                                reader,
                                "Estado"),
                            ValorTexto3 = LeerTexto(
                                reader,
                                "ValorTexto3")
                        });
                    }

                    return parametros;
                }
            }
        }

        private static string LeerTexto(
            IDataRecord reader,
            string columna)
        {
            var ordinal = reader.GetOrdinal(columna);
            return reader.IsDBNull(ordinal)
                ? null
                : Convert.ToString(reader.GetValue(ordinal));
        }

        private static int? LeerNumeroNullable(
            IDataRecord reader,
            string columna)
        {
            var ordinal = reader.GetOrdinal(columna);
            return reader.IsDBNull(ordinal)
                ? (int?)null
                : Convert.ToInt32(reader.GetValue(ordinal));
        }
    }
}
