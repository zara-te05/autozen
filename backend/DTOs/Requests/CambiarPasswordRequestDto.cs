namespace Autozen.Api.DTOs;

public class CambiarPasswordRequestDto
{
    public string Actual { get; set; } = string.Empty;
    public string Nueva { get; set; } = string.Empty;
}
