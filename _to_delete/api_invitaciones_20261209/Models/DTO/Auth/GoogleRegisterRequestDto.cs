using System.ComponentModel.DataAnnotations;
using BocciaCoaching.Utils;

namespace BocciaCoaching.Models.DTO.Auth;

public class GoogleRegisterRequestDto : FirebaseLoginRequestDto
{
    [Required(ErrorMessage = "El nombre es requerido")]
    public string Name { get; set; } = string.Empty;
    public string Region { get; set; } = string.Empty;
    /// <summary>ES: País ISO 3166-1 alfa-2 (opcional; tiene prioridad sobre Region).</summary>
    public string? CountryCode { get; set; }
    public Guid Rol { get; set; } = RoleIds.Coach;
}
