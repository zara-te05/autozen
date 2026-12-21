using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using Autozen.Api.Repositories;
using Microsoft.AspNetCore.Authentication.JwtBearer;

namespace Autozen.Api;

/// <summary>
/// Sesiones revocables: el token lleva la versión de sesión del usuario (claim "sv") y en cada petición
/// se compara con la de la base. Si el usuario fue eliminado, o cambió su contraseña, rol o área,
/// la versión ya no coincide y el token deja de servir al instante (aunque no haya expirado).
/// </summary>
public static class Sesiones
{
    public const string ClaimVersion = "sv";

    public const string MensajeRevocada = "Tu sesión ya no es válida. Vuelve a iniciar sesión.";

    public static int? IdUsuario(ClaimsPrincipal? usuario)
    {
        var sub = usuario?.FindFirstValue(ClaimTypes.NameIdentifier) ?? usuario?.FindFirstValue(JwtRegisteredClaimNames.Sub);
        return int.TryParse(sub, out var id) ? id : null;
    }

    /// <summary>Evento OnTokenValidated del JwtBearer: una consulta por clave primaria por petición.</summary>
    public static async Task ValidarAsync(TokenValidatedContext contexto)
    {
        var id = IdUsuario(contexto.Principal);
        if (id is null || !int.TryParse(contexto.Principal?.FindFirstValue(ClaimVersion), out var versionToken))
        {
            // Tokens emitidos antes de esta versión (sin "sv"): se pide volver a iniciar sesión una vez
            contexto.Fail(MensajeRevocada);
            return;
        }

        var repositorio = contexto.HttpContext.RequestServices.GetRequiredService<IUsuarioRepository>();
        var versionActual = await repositorio.GetVersionSesionAsync(id.Value);
        if (versionActual != versionToken)
            contexto.Fail(MensajeRevocada);
    }
}
