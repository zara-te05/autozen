using System.Data;
using Autozen.Api.Data;
using Autozen.Api.DTOs;
using Autozen.Api.Models;
using Dapper;

namespace Autozen.Api.Repositories;

public interface IUsuarioRepository
{
    Task<IEnumerable<Usuario>> GetAllAsync();
    Task<Usuario?> GetByIdAsync(int id);
    Task<Usuario> CreateAsync(CreateUsuarioDto dto);
    Task<Usuario?> GetByUsername(string username);
    Task<bool> UpdateAsync(int id, CreateUsuarioDto dto);
    Task<bool> DeleteAsync(int id);

    /// <summary>
    /// Baja sin borrar: conserva el historial de quien ya tiene proyectos o compras a su nombre.
    /// Cierra sus sesiones y libera su nombre de usuario para poder reutilizarlo.
    /// </summary>
    Task<bool> DesactivarAsync(int id);

    /// <summary>Versión de sesión vigente del usuario, o null si ya no existe.</summary>
    Task<int?> GetVersionSesionAsync(int id);

    /// <summary>Invalida todos los tokens del usuario. Opcionalmente marca su contraseña como temporal.</summary>
    Task<int> RevocarSesionesAsync(int id, bool? debeCambiarPassword = null);

    /// <summary>Guarda la nueva contraseña (ya cifrada), quita la marca de temporal y revoca los tokens anteriores.</summary>
    Task<int> CambiarPasswordAsync(int id, string passwordHash);
}

public class UsuarioRepository : IUsuarioRepository
{
    private readonly DapperContext _context;

    public UsuarioRepository(DapperContext context)
    {
        _context = context;
    }

    public async Task<IEnumerable<Usuario>> GetAllAsync()
    {
        const string query = "SELECT \"id_usuario\" AS \"IdUsuario\", \"trabajador_id\" AS \"TrabajadorId\", \"nombre\" AS \"Nombre\", \"username\" AS \"Username\", \"rol\" AS \"Rol\", \"puestoTrabajo\" AS \"PuestoTrabajo\", \"metodoContacto\" AS \"MetodoContacto\", \"area\" AS \"Area\", \"version_sesion\" AS \"VersionSesion\", \"debe_cambiar_password\" AS \"DebeCambiarPassword\" FROM USUARIO WHERE activo;";
        return await _context.RunAsync((connection, tx) => connection.QueryAsync<Usuario>(query, transaction: tx));
    }

    public async Task<Usuario?> GetByIdAsync(int id)
    {
        const string query = "SELECT \"id_usuario\" AS \"IdUsuario\", \"trabajador_id\" AS \"TrabajadorId\", \"nombre\" AS \"Nombre\", \"username\" AS \"Username\", \"rol\" AS \"Rol\", \"password\" AS \"Password\", \"puestoTrabajo\" AS \"PuestoTrabajo\", \"metodoContacto\" AS \"MetodoContacto\", \"area\" AS \"Area\", \"version_sesion\" AS \"VersionSesion\", \"debe_cambiar_password\" AS \"DebeCambiarPassword\" FROM USUARIO WHERE \"id_usuario\" = @Id AND activo;";
        return await _context.RunAsync((connection, tx) => connection.QueryFirstOrDefaultAsync<Usuario>(query, new { Id = id }, transaction: tx));
    }

    public async Task<Usuario?> GetByUsername(string username)
    {
        const string query = "SELECT \"id_usuario\" AS \"IdUsuario\", \"trabajador_id\" AS \"TrabajadorId\", \"nombre\" AS \"Nombre\", \"username\" AS \"Username\", \"password\" AS \"Password\", \"rol\" AS \"Rol\", \"puestoTrabajo\" AS \"PuestoTrabajo\", \"metodoContacto\" AS \"MetodoContacto\", \"area\" AS \"Area\", \"version_sesion\" AS \"VersionSesion\", \"debe_cambiar_password\" AS \"DebeCambiarPassword\" FROM USUARIO WHERE lower(\"username\") = lower(@Username) AND activo " +
                             "ORDER BY (\"username\" = @Username) DESC LIMIT 1;";

        return await _context.RunAsync((connection, tx) => connection.QueryFirstOrDefaultAsync<Usuario>(query, new { Username = username }, transaction: tx));
    }

    public async Task<Usuario> CreateAsync(CreateUsuarioDto dto)
    {
        const string query = "INSERT INTO USUARIO (\"trabajador_id\", \"nombre\", \"username\", \"rol\", \"password\", \"puestoTrabajo\", \"metodoContacto\", \"area\", \"debe_cambiar_password\") " +
                             "VALUES (@TrabajadorId, @Nombre, @Username, @Rol, @Password, @PuestoTrabajo, @MetodoContacto, @Area, @DebeCambiarPassword) " +
                             "RETURNING \"id_usuario\" AS \"IdUsuario\", \"trabajador_id\" AS \"TrabajadorId\", \"nombre\" AS \"Nombre\", \"username\" AS \"Username\", \"rol\" AS \"Rol\", \"puestoTrabajo\" AS \"PuestoTrabajo\", \"metodoContacto\" AS \"MetodoContacto\", \"area\" AS \"Area\", \"version_sesion\" AS \"VersionSesion\", \"debe_cambiar_password\" AS \"DebeCambiarPassword\";";

        return await _context.RunAsync((connection, tx) => connection.QuerySingleAsync<Usuario>(query, dto, transaction: tx));
    }

    public async Task<bool> UpdateAsync(int id, CreateUsuarioDto dto)
    {
        const string query = "UPDATE USUARIO SET \"trabajador_id\" = @TrabajadorId, \"nombre\" = @Nombre, \"username\" = @Username, \"rol\" = @Rol, \"password\" = @Password, \"puestoTrabajo\" = @PuestoTrabajo, \"metodoContacto\" = @MetodoContacto, \"area\" = @Area WHERE \"id_usuario\" = @Id;";

        var parameters = new DynamicParameters(dto);
        parameters.Add("Id", id);
        var rowsAffected = await _context.RunAsync((connection, tx) => connection.ExecuteAsync(query, parameters, transaction: tx));
        return rowsAffected > 0;
    }

    public async Task<bool> DeleteAsync(int id)
    {
        const string query = "DELETE FROM USUARIO WHERE \"id_usuario\" = @Id;";
        var rowsAffected = await _context.RunAsync((connection, tx) => connection.ExecuteAsync(query, new { Id = id }, transaction: tx));
        return rowsAffected > 0;
    }

    public async Task<bool> DesactivarAsync(int id)
    {
        var filas = await _context.RunAsync((connection, tx) => connection.ExecuteAsync(
            "UPDATE USUARIO SET activo = FALSE, version_sesion = version_sesion + 1, username = username || '#baja' || id_usuario " +
            "WHERE id_usuario = @Id AND activo;", new { Id = id }, transaction: tx));
        return filas > 0;
    }

    public Task<int?> GetVersionSesionAsync(int id) =>
        _context.RunAsync((connection, tx) => connection.QueryFirstOrDefaultAsync<int?>(
            "SELECT version_sesion FROM USUARIO WHERE id_usuario = @Id AND activo;", new { Id = id }, transaction: tx));

    public Task<int> RevocarSesionesAsync(int id, bool? debeCambiarPassword = null) =>
        _context.RunAsync((connection, tx) => connection.QuerySingleAsync<int>(
            "UPDATE USUARIO SET version_sesion = version_sesion + 1, " +
            "debe_cambiar_password = COALESCE(@Debe, debe_cambiar_password) WHERE id_usuario = @Id RETURNING version_sesion;",
            new { Id = id, Debe = debeCambiarPassword }, transaction: tx));

    public Task<int> CambiarPasswordAsync(int id, string passwordHash) =>
        _context.RunAsync((connection, tx) => connection.QuerySingleAsync<int>(
            "UPDATE USUARIO SET password = @Hash, debe_cambiar_password = FALSE, version_sesion = version_sesion + 1 " +
            "WHERE id_usuario = @Id RETURNING version_sesion;",
            new { Id = id, Hash = passwordHash }, transaction: tx));
}
