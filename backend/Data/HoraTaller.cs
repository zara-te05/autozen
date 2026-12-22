namespace Autozen.Api.Data;

/// <summary>
/// Hora local del taller (Ciudad de México), sin depender de la zona horaria del servidor:
/// en la nube los contenedores suelen estar en UTC y todo se guardaba 6 horas adelantado.
/// </summary>
public static class HoraTaller
{
    public const string Zona = "America/Mexico_City";

    private static readonly TimeZoneInfo ZonaTaller = TimeZoneInfo.FindSystemTimeZoneById(Zona);

    public static DateTime Ahora =>
        DateTime.SpecifyKind(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, ZonaTaller), DateTimeKind.Unspecified);
}
