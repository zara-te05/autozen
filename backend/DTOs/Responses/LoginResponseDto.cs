namespace Autozen.Api.DTOs;

public class LoginResponseDto
{
    public string Token { get; set; } = string.Empty;
    public int IdUsuario { get; set; }
    public string Username { get; set; } = string.Empty;
    public string Rol { get; set; } = string.Empty;
    public string? Nombre { get; set; }
    public string? Area { get; set; }

    /// <summary>La app debe pedir cambiar la contraseña temporal antes de continuar.</summary>
    public bool DebeCambiarPassword { get; set; }
    public DateTime Expira { get; set; }
}
