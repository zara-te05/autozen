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

    public AuthController(AuthService authService)
    {
        _authService = authService;
    }

    [AllowAnonymous]
    [EnableRateLimiting(Politicas.Login)]
    [HttpPost("login")]
    public async Task<IActionResult> Login([FromBody] LoginRequestDTO request)
    {
        var resultado = await _authService.LoginAsync(request);
        if (resultado == null)
        {
            return Problem(detail: "Credenciales inválidas.", statusCode: StatusCodes.Status401Unauthorized);
        }

        return Ok(resultado);
    }

    /// <summary>Cualquier usuario con sesión cambia su propia contraseña. Devuelve un token nuevo.</summary>
    [Authorize]
    [EnableRateLimiting(Politicas.Login)] // Limita intentos para adivinar la contraseña actual
    [HttpPost("cambiar-password")]
    public async Task<IActionResult> CambiarPassword([FromBody] CambiarPasswordRequestDto request)
    {
        var id = Sesiones.IdUsuario(User);
        if (id is null) return Problem(detail: Sesiones.MensajeRevocada, statusCode: StatusCodes.Status401Unauthorized);

        try
        {
            return Ok(await _authService.CambiarPasswordAsync(id.Value, request));
        }
        catch (UnauthorizedAccessException ex)
        {
            return Problem(detail: ex.Message, statusCode: StatusCodes.Status401Unauthorized);
        }
        catch (InvalidOperationException ex)
        {
            return Problem(detail: ex.Message, statusCode: StatusCodes.Status400BadRequest);
        }
    }
}
