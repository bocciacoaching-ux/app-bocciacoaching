using BocciaCoaching.Repositories.Subscriptions;
using BocciaCoaching.Data;
using BocciaCoaching.Infrastructure.Auth;
using BocciaCoaching.Models.DTO.Admin;
using BocciaCoaching.Models.DTO.General;
using BocciaCoaching.Models.Entities;
using BocciaCoaching.Utils;
using Microsoft.EntityFrameworkCore;

namespace BocciaCoaching.Repositories.Admin
{
    public interface IAdminUserRepository
    {
        Task<PagedResult<AdminUserListItemDto>> SearchAsync(AdminUserQuery query, CancellationToken cancellationToken = default);
        Task<AdminUserDetailDto?> GetDetailAsync(Guid userId, CancellationToken cancellationToken = default);
        Task<User?> GetTrackedAsync(Guid userId, CancellationToken cancellationToken = default);
        Task<bool> EmailInUseAsync(string email, Guid? excludeUserId = null, CancellationToken cancellationToken = default);
        Task AddAsync(User user, IEnumerable<Guid> roleIds, CancellationToken cancellationToken = default);
        Task<List<Guid>> GetRoleIdsAsync(Guid userId, CancellationToken cancellationToken = default);
        Task SetRolesAsync(Guid userId, IReadOnlyCollection<Guid> roleIds, CancellationToken cancellationToken = default);

        /// <summary>ES: Admins activos (sin bloqueo), excluyendo opcionalmente a uno.</summary>
        Task<int> CountActiveAdminsAsync(Guid? excludeUserId = null, CancellationToken cancellationToken = default);

        Task SaveChangesAsync(CancellationToken cancellationToken = default);
    }

    public class AdminUserRepository(ApplicationDbContext context) : IAdminUserRepository
    {
        public async Task<PagedResult<AdminUserListItemDto>> SearchAsync(AdminUserQuery query, CancellationToken cancellationToken = default)
        {
            var users = context.Users.AsNoTracking();

            if (!string.IsNullOrWhiteSpace(query.Search))
            {
                var term = query.Search.Trim();
                users = users.Where(u =>
                    (u.FirstName != null && u.FirstName.Contains(term)) ||
                    (u.LastName != null && u.LastName.Contains(term)) ||
                    (u.Email != null && u.Email.Contains(term)) ||
                    (u.Dni != null && u.Dni.Contains(term)));
            }

            if (AuthRoles.ToRoleId(query.Role) is { } roleId)
                users = users.Where(u => u.UserRoles!.Any(ur => ur.RolId == roleId));

            if (query.Active is { } active)
                users = active ? users.Where(u => u.DisabledAt == null) : users.Where(u => u.DisabledAt != null);

            if (!string.IsNullOrWhiteSpace(query.CountryCode))
            {
                var cc = query.CountryCode.Trim().ToUpperInvariant();
                users = users.Where(u => u.CountryCode == cc);
            }

            if (!string.IsNullOrWhiteSpace(query.SubdivisionCode))
            {
                var sc = query.SubdivisionCode.Trim().ToUpperInvariant();
                users = users.Where(u => u.SubdivisionCode == sc);
            }

            if (query.PlanId is { } planId)
                users = users.Where(u => context.Subscriptions.Any(s =>
                    s.UserId == u.UserId && s.Status == "active" && s.SubscriptionTypeId == planId));

            var total = await users.CountAsync(cancellationToken);

            var page = await users
                .OrderByDescending(u => u.CreatedAt)
                .Skip(query.Skip)
                .Take(query.PageSize)
                .Select(u => new
                {
                    u.UserId, u.FirstName, u.LastName, u.Email, u.Dni, u.DisabledAt,
                    u.MustChangePassword, u.LastLoginAt, u.CreatedAt,
                    u.Country, u.CountryCode, u.SubdivisionCode, u.MunicipalityCode, u.City,
                    RoleIds = u.UserRoles!.Select(ur => ur.RolId).ToList(),
                    PlanName = context.Subscriptions
                        .Where(s => s.UserId == u.UserId && s.Status == "active")
                        .OrderByDescending(s => s.StartDate)
                        .Select(s => s.SubscriptionType!.Name)
                        .FirstOrDefault()
                })
                .ToListAsync(cancellationToken);

            return new PagedResult<AdminUserListItemDto>
            {
                Page = query.Page,
                PageSize = query.PageSize,
                TotalItems = total,
                Items = page.Select(u => new AdminUserListItemDto
                {
                    UserId = u.UserId,
                    FirstName = u.FirstName,
                    LastName = u.LastName,
                    Email = u.Email,
                    Dni = u.Dni,
                    Roles = RoleNames(u.RoleIds),
                    IsActive = u.DisabledAt == null,
                    MustChangePassword = u.MustChangePassword,
                    LastLoginAt = u.LastLoginAt,
                    CreatedAt = u.CreatedAt,
                    PlanName = u.PlanName,
                    CountryCode = u.CountryCode,
                    Location = LocationText(u.Country, u.CountryCode, u.SubdivisionCode, u.MunicipalityCode, u.City)
                }).ToList()
            };
        }

        public async Task<AdminUserDetailDto?> GetDetailAsync(Guid userId, CancellationToken cancellationToken = default)
        {
            var now = DateTime.UtcNow;
            var u = await context.Users
                .AsNoTracking()
                .Where(x => x.UserId == userId)
                .Select(x => new
                {
                    x.UserId, x.FirstName, x.LastName, x.Email, x.Dni, x.Address, x.Country, x.Category, x.Image,
                    x.CountryCode, x.SubdivisionCode, x.MunicipalityCode, x.City,
                    x.Seniority, x.BirthDate, x.Gender, x.DocumentType, x.Phone, x.EmergencyContactName,
                    x.EmergencyContactPhone, x.DominantHand, x.SportAssistant, x.Club,
                    x.HeightCm, x.WeightKg, x.ShirtSize, x.JacketSize, x.PantsSize, x.ShoeSize, x.SizeNotes,
                    x.Status, x.DisabledAt, x.DisabledReason, x.MustChangePassword, x.LastLoginAt,
                    x.CreatedAt, x.UpdatedAt,
                    RoleIds = x.UserRoles!.Select(ur => ur.RolId).ToList(),
                    ActiveSessions = context.RefreshTokens.Count(t => t.UserId == x.UserId && t.RevokedAt == null && t.ExpiresAt > now),
                    TeamsCount = context.TeamsUsers.Count(tu => tu.UserId == x.UserId && tu.Status)
                })
                .FirstOrDefaultAsync(cancellationToken);

            if (u is null)
                return null;

            return new AdminUserDetailDto
            {
                UserId = u.UserId,
                FirstName = u.FirstName,
                LastName = u.LastName,
                Email = u.Email,
                Dni = u.Dni,
                Address = u.Address,
                Country = u.Country,
                CountryCode = u.CountryCode,
                SubdivisionCode = u.SubdivisionCode,
                MunicipalityCode = u.MunicipalityCode,
                City = u.City,
                Location = LocationText(u.Country, u.CountryCode, u.SubdivisionCode, u.MunicipalityCode, u.City),
                Category = u.Category,
                Image = u.Image,
                Seniority = u.Seniority,
                BirthDate = u.BirthDate,
                Gender = u.Gender,
                DocumentType = u.DocumentType,
                Phone = u.Phone,
                EmergencyContactName = u.EmergencyContactName,
                EmergencyContactPhone = u.EmergencyContactPhone,
                DominantHand = u.DominantHand,
                HeightCm = u.HeightCm,
                WeightKg = u.WeightKg,
                ShirtSize = u.ShirtSize,
                JacketSize = u.JacketSize,
                PantsSize = u.PantsSize,
                ShoeSize = u.ShoeSize,
                SizeNotes = u.SizeNotes,
                SportAssistant = u.SportAssistant,
                Club = u.Club,
                Status = u.Status,
                Roles = RoleNames(u.RoleIds),
                IsActive = u.DisabledAt == null,
                DisabledAt = u.DisabledAt,
                DisabledReason = u.DisabledReason,
                MustChangePassword = u.MustChangePassword,
                LastLoginAt = u.LastLoginAt,
                CreatedAt = u.CreatedAt,
                UpdatedAt = u.UpdatedAt,
                ActiveSessions = u.ActiveSessions,
                TeamsCount = u.TeamsCount
            };
        }

        public Task<User?> GetTrackedAsync(Guid userId, CancellationToken cancellationToken = default)
            => context.Users.FirstOrDefaultAsync(u => u.UserId == userId, cancellationToken);

        public Task<bool> EmailInUseAsync(string email, Guid? excludeUserId = null, CancellationToken cancellationToken = default)
        {
            var normalized = email.Trim();
            return context.Users.AnyAsync(u => u.Email == normalized && (excludeUserId == null || u.UserId != excludeUserId), cancellationToken);
        }

        public async Task AddAsync(User user, IEnumerable<Guid> roleIds, CancellationToken cancellationToken = default)
        {
            context.Users.Add(user);
            foreach (var roleId in roleIds.Distinct())
                context.UserRoles.Add(new UserRol { Id = Guid.NewGuid(), UserId = user.UserId, RolId = roleId, DateCreation = DateTime.UtcNow });
            // Todo usuario nuevo empieza con el plan por defecto (Free).
            await DefaultPlanAssigner.AttachAsync(context, user, cancellationToken);
            await context.SaveChangesAsync(cancellationToken);
        }

        public Task<List<Guid>> GetRoleIdsAsync(Guid userId, CancellationToken cancellationToken = default)
            => context.UserRoles.Where(ur => ur.UserId == userId).Select(ur => ur.RolId).ToListAsync(cancellationToken);

        public async Task SetRolesAsync(Guid userId, IReadOnlyCollection<Guid> roleIds, CancellationToken cancellationToken = default)
        {
            var current = await context.UserRoles.Where(ur => ur.UserId == userId).ToListAsync(cancellationToken);
            context.UserRoles.RemoveRange(current.Where(ur => !roleIds.Contains(ur.RolId)));
            foreach (var roleId in roleIds.Where(id => current.All(ur => ur.RolId != id)))
                context.UserRoles.Add(new UserRol { Id = Guid.NewGuid(), UserId = userId, RolId = roleId, DateCreation = DateTime.UtcNow });
            await context.SaveChangesAsync(cancellationToken);
        }

        public Task<int> CountActiveAdminsAsync(Guid? excludeUserId = null, CancellationToken cancellationToken = default)
            => context.Users.CountAsync(u => u.DisabledAt == null &&
                                             (excludeUserId == null || u.UserId != excludeUserId) &&
                                             u.UserRoles!.Any(ur => ur.RolId == RoleIds.Admin), cancellationToken);

        public Task SaveChangesAsync(CancellationToken cancellationToken = default)
            => context.SaveChangesAsync(cancellationToken);

        /// <summary>ES: "Montería, Córdoba, Colombia" con el catálogo; si no hay códigos, el país en texto.</summary>
        private static string? LocationText(string? country, string? countryCode, string? subdivisionCode, string? municipalityCode, string? city)
        {
            var geo = BocciaCoaching.Services.Geo.GeoCatalog.Current;
            if (geo == null || string.IsNullOrWhiteSpace(countryCode)) return country;
            var (place, _) = geo.Resolve(countryCode, subdivisionCode, municipalityCode, city);
            return place?.Display ?? country;
        }

        private static List<string> RoleNames(IEnumerable<Guid> roleIds)
            => roleIds.Select(AuthRoles.FromRoleId).OfType<string>().Distinct().OrderBy(r => r).ToList();
    }
}
