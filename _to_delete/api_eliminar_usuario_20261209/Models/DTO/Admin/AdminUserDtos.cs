using System.ComponentModel.DataAnnotations;
using BocciaCoaching.Models.DTO.General;

namespace BocciaCoaching.Models.DTO.Admin
{
    /// <summary>ES: Filtros del listado de usuarios del back office.</summary>
    public class AdminUserQuery : PageQuery
    {
        /// <summary>Busca en nombre, apellido, email y documento.</summary>
        public string? Search { get; set; }

        /// <summary>Admin, Coach, Athlete o Support.</summary>
        public string? Role { get; set; }

        /// <summary>true = solo activos; false = solo bloqueados; null = todos.</summary>
        public bool? Active { get; set; }

        /// <summary>ES: Filtra por plan asignado (suscripción activa).</summary>
        public Guid? PlanId { get; set; }

        /// <summary>ES: Filtra por país (ISO 3166-1 alfa-2).</summary>
        public string? CountryCode { get; set; }

        /// <summary>ES: Filtra por departamento/estado (ISO 3166-2).</summary>
        public string? SubdivisionCode { get; set; }
    }

    public class AdminUserListItemDto
    {
        public Guid UserId { get; set; }
        public string? FirstName { get; set; }
        public string? LastName { get; set; }
        public string? Email { get; set; }
        public string? Dni { get; set; }
        public List<string> Roles { get; set; } = new();

        /// <summary>false si la cuenta está bloqueada desde el back office.</summary>
        public bool IsActive { get; set; }

        public bool MustChangePassword { get; set; }
        public DateTime? LastLoginAt { get; set; }
        public DateTime CreatedAt { get; set; }

        /// <summary>ES: Plan de la suscripción activa. Null = usa el plan por defecto.</summary>
        public string? PlanName { get; set; }

        /// <summary>ES: Ubicación para mostrar ("Montería, Córdoba, Colombia").</summary>
        public string? Location { get; set; }
        public string? CountryCode { get; set; }
    }

    public class AdminUserDetailDto : AdminUserListItemDto
    {
        public string? Address { get; set; }
        public string? Country { get; set; }
        public string? SubdivisionCode { get; set; }
        public string? MunicipalityCode { get; set; }
        public string? City { get; set; }
        public string? Category { get; set; }
        public string? Image { get; set; }
        public DateTime? Seniority { get; set; }
        public DateTime? BirthDate { get; set; }
        public string? Gender { get; set; }
        public string? DocumentType { get; set; }
        public string? Phone { get; set; }
        public string? EmergencyContactName { get; set; }
        public string? EmergencyContactPhone { get; set; }
        public string? DominantHand { get; set; }
        /// <summary>ES: Estatura en centímetros.</summary>
        public double? HeightCm { get; set; }
        /// <summary>ES: Peso en kilogramos.</summary>
        public double? WeightKg { get; set; }
        /// <summary>ES: Talla de camiseta (XS…XXXL o talla infantil).</summary>
        public string? ShirtSize { get; set; }
        /// <summary>ES: Talla de chaqueta o sudadera superior.</summary>
        public string? JacketSize { get; set; }
        /// <summary>ES: Talla de pantalón o sudadera.</summary>
        public string? PantsSize { get; set; }
        /// <summary>ES: Talla de calzado (p. ej. 38, 40.5).</summary>
        public string? ShoeSize { get; set; }
        /// <summary>ES: Observaciones de medidas o adaptaciones (silla, prótesis, corte especial).</summary>
        public string? SizeNotes { get; set; }
        public string? SportAssistant { get; set; }
        public string? Club { get; set; }
        public bool? Status { get; set; }
        public DateTime? DisabledAt { get; set; }
        public string? DisabledReason { get; set; }
        public DateTime? UpdatedAt { get; set; }

        /// <summary>Sesiones abiertas (refresh tokens vigentes).</summary>
        public int ActiveSessions { get; set; }

        public int TeamsCount { get; set; }
    }

    public class AdminCreateUserDto
    {
        [Required(ErrorMessage = "El nombre es requerido"), MaxLength(100)]
        public string FirstName { get; set; } = string.Empty;

        [MaxLength(100)]
        public string? LastName { get; set; }

        [Required(ErrorMessage = "El email es requerido"), EmailAddress(ErrorMessage = "El formato del email no es válido"), MaxLength(150)]
        public string Email { get; set; } = string.Empty;

        [MaxLength(30)]
        public string? Dni { get; set; }

        [MaxLength(100)]
        public string? Country { get; set; }

        /// <summary>ES: País ISO 3166-1 alfa-2.</summary>
        [MaxLength(2)]
        public string? CountryCode { get; set; }
        /// <summary>ES: Departamento/estado ISO 3166-2.</summary>
        [MaxLength(10)]
        public string? SubdivisionCode { get; set; }
        /// <summary>ES: Municipio (DIVIPOLA en Colombia, IBGE en Brasil).</summary>
        [MaxLength(10)]
        public string? MunicipalityCode { get; set; }
        [MaxLength(100)]
        public string? City { get; set; }

        /// <summary>Uno o más de: Admin, Coach, Athlete, Support.</summary>
        [Required, MinLength(1, ErrorMessage = "Asigna al menos un rol")]
        public List<string> Roles { get; set; } = new();
    }

    public class AdminUpdateUserDto
    {
        [Required(ErrorMessage = "El nombre es requerido"), MaxLength(100)]
        public string FirstName { get; set; } = string.Empty;

        [MaxLength(100)]
        public string? LastName { get; set; }

        [Required(ErrorMessage = "El email es requerido"), EmailAddress(ErrorMessage = "El formato del email no es válido"), MaxLength(150)]
        public string Email { get; set; } = string.Empty;

        [MaxLength(30)]
        public string? Dni { get; set; }

        [MaxLength(200)]
        public string? Address { get; set; }

        [MaxLength(100)]
        public string? Country { get; set; }

        /// <summary>ES: País ISO 3166-1 alfa-2.</summary>
        [MaxLength(2)]
        public string? CountryCode { get; set; }
        /// <summary>ES: Departamento/estado ISO 3166-2.</summary>
        [MaxLength(10)]
        public string? SubdivisionCode { get; set; }
        /// <summary>ES: Municipio (DIVIPOLA en Colombia, IBGE en Brasil).</summary>
        [MaxLength(10)]
        public string? MunicipalityCode { get; set; }
        [MaxLength(100)]
        public string? City { get; set; }

        [MaxLength(50)]
        public string? Category { get; set; }
    }

    public class AdminSetStatusDto
    {
        /// <summary>false bloquea la cuenta y cierra sus sesiones; true la reactiva.</summary>
        public bool Active { get; set; }

        [MaxLength(250)]
        public string? Reason { get; set; }
    }

    public class AdminSetRolesDto
    {
        [Required, MinLength(1, ErrorMessage = "Asigna al menos un rol")]
        public List<string> Roles { get; set; } = new();
    }

    /// <summary>
    /// ES: Contraseña temporal generada por el back office. Se muestra UNA sola vez: no se guarda en claro
    /// ni se envía por correo. El usuario deberá cambiarla al iniciar sesión.
    /// </summary>
    public class AdminTemporaryPasswordDto
    {
        public Guid UserId { get; set; }
        public string TemporaryPassword { get; set; } = string.Empty;
        public bool MustChangePassword { get; set; } = true;
    }

    public class AdminCreatedUserDto
    {
        public AdminUserDetailDto User { get; set; } = new();
        public string TemporaryPassword { get; set; } = string.Empty;
    }

    /// <summary>ES: Indicadores del back office.</summary>
    public class BackOfficeDashboardDto
    {
        public int TotalUsers { get; set; }
        public int DisabledUsers { get; set; }
        public int NewUsersLast30Days { get; set; }
        public int ActiveUsersLast30Days { get; set; }
        public Dictionary<string, int> UsersByRole { get; set; } = new();

        public int OpenPqrs { get; set; }
        public int OverduePqrs { get; set; }
        public int PqrsDueInNext3BusinessDays { get; set; }
        public Dictionary<string, int> PqrsByStatus { get; set; } = new();
        public Dictionary<string, int> PqrsByType { get; set; } = new();

        public int OpenTickets { get; set; }
        public int OverdueTickets { get; set; }
        public int UnassignedTickets { get; set; }
        public Dictionary<string, int> TicketsByStatus { get; set; } = new();
        public Dictionary<string, int> OpenTicketsByPriority { get; set; } = new();
    }
}
