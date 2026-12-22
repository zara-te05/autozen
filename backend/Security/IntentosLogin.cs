using System.Collections.Concurrent;

namespace Autozen.Api;

/// <summary>
/// Frena a quien intenta adivinar una contraseña: 5 fallos en un minuto para el mismo usuario desde la misma IP.
/// Cuenta por usuario + IP (y solo los fallos) porque en el taller todos salen a internet con la misma IP.
/// </summary>
public class IntentosLogin
{
    private const int MaxFallos = 5;
    private const int MaxClaves = 5000;
    private static readonly TimeSpan Ventana = TimeSpan.FromMinutes(1);

    private readonly ConcurrentDictionary<string, (int Fallos, DateTime Inicio)> _fallos = new();

    private static string Clave(string? usuario, string? ip) => $"{usuario?.Trim().ToLowerInvariant()}|{ip}";

    public bool Bloqueado(string? usuario, string? ip) =>
        _fallos.TryGetValue(Clave(usuario, ip), out var f) && f.Fallos >= MaxFallos && DateTime.UtcNow - f.Inicio < Ventana;

    public void RegistrarFallo(string? usuario, string? ip)
    {
        var ahora = DateTime.UtcNow;
        if (_fallos.Count > MaxClaves)
        {
            foreach (var vencido in _fallos.Where(f => ahora - f.Value.Inicio >= Ventana))
                _fallos.TryRemove(vencido.Key, out _);
        }
        _fallos.AddOrUpdate(Clave(usuario, ip), (1, ahora),
            (_, f) => ahora - f.Inicio >= Ventana ? (1, ahora) : (f.Fallos + 1, f.Inicio));
    }

    public void Limpiar(string? usuario, string? ip) => _fallos.TryRemove(Clave(usuario, ip), out _);
}
