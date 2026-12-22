using Autozen.Api.DTOs;
using Autozen.Api.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Autozen.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public class AuthController : ControllerBase
{
    private readonly AuthService _authService;
    private readonly IntentosLogin _intentos;

    public AuthController(AuthService authService, IntentosLogin intentos)
    {
        _authService = authService;
        _intentos = intentos;
    }

    private string? Ip => HttpContext.Connection.RemoteIpAddress?.ToString();

    private ObjectResult DemasiadosIntentos() =>
        Problem(detail: "Demasiados intentos. Espera un minuto e intenta de nuevo.", statusCode: StatusCodes.Status429TooManyRequests);

    [AllowAnonymous]
    [EnableRateLimiting(Politicas.Login)]
    [HttpPost("login")]
    public async Task<IActionResult> Login([FromBody] LoginRequestDTO request)
    {
        if (_intentos.Bloqueado(request.Username, Ip)) return DemasiadosIntentos();

        var resultado = await _authService.LoginAsync(request);
        if (resultado == null)
        {
            _intentos.RegistrarFallo(request.Username, Ip);
            return Problem(detail: "Credenciales inválidas.", statusCode: StatusCodes.Status401Unauthorized);
        }

        _intentos.Limpiar(request.Username, Ip);
        return Ok(resultado);
    }

    /// <summary>Cualquier usuario con sesión cambia su propia contraseña. Devuelve un token nuevo.</summary>
    [Authorize]
    [EnableRateLimiting(Politicas.Login)]
    [HttpPost("cambiar-password")]
    public async Task<IActionResult> CambiarPassword([FromBody] CambiarPasswordRequestDto request)
    {
        var id = Sesiones.IdUsuario(User);
        if (id is null) return Problem(detail: Sesiones.MensajeRevocada, statusCode: StatusCodes.Status401Unauthorized);

        // Mismo freno que el login, por usuario: evita adivinar la contraseña actual desde una sesión abierta
        var clave = $"cambio#{id}";
        if (_intentos.Bloqueado(clave, Ip)) return DemasiadosIntentos();

        try
        {
            var respuesta = await _authService.CambiarPasswordAsync(id.Value, request);
            _intentos.Limpiar(clave, Ip);
            return Ok(respuesta);
        }
        catch (UnauthorizedAccessException ex)
        {
            return Problem(detail: ex.Message, statusCode: StatusCodes.Status401Unauthorized);
        }
        catch (InvalidOperationException ex)
        {
            _intentos.RegistrarFallo(clave, Ip);
            return Problem(detail: ex.Message, statusCode: StatusCodes.Status400BadRequest);
        }
    }
}
