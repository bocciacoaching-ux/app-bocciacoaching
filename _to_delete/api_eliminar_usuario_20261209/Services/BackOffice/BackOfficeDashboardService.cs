using BocciaCoaching.Data;
using BocciaCoaching.Infrastructure.Auth;
using BocciaCoaching.Models.DTO.Admin;
using BocciaCoaching.Models.DTO.General;
using BocciaCoaching.Models.Entities;
using BocciaCoaching.Utils;
using Microsoft.EntityFrameworkCore;

namespace BocciaCoaching.Services.BackOffice
{
    public interface IBackOfficeDashboardService
    {
        Task<ResponseContract<BackOfficeDashboardDto>> GetAsync(CancellationToken cancellationToken = default);
    }

    /// <summary>ES: Indicadores del back office (usuarios, PQRS y tickets).</summary>
    public sealed class BackOfficeDashboardService(ApplicationDbContext context, BackOfficeClock clock) : IBackOfficeDashboardService
    {
        public async Task<ResponseContract<BackOfficeDashboardDto>> GetAsync(CancellationToken cancellationToken = default)
        {
            var now = clock.UtcNow;
            var today = clock.LocalToday;
            var since = now.AddDays(-30);
            var dueLimit = ColombianCalendar.AddBusinessDays(today, 3);

            var dto = new BackOfficeDashboardDto
            {
                TotalUsers = await context.Users.CountAsync(cancellationToken),
                DisabledUsers = await context.Users.CountAsync(u => u.DisabledAt != null, cancellationToken),
                NewUsersLast30Days = await context.Users.CountAsync(u => u.CreatedAt >= since, cancellationToken),
                ActiveUsersLast30Days = await context.Users.CountAsync(u => u.LastLoginAt >= since, cancellationToken),

                OpenPqrs = await context.Pqrs.CountAsync(p => p.Status == PqrsStatus.Radicada || p.Status == PqrsStatus.EnTramite, cancellationToken),
                OverduePqrs = await context.Pqrs.CountAsync(p => (p.Status == PqrsStatus.Radicada || p.Status == PqrsStatus.EnTramite) && p.DueDate < today, cancellationToken),
                PqrsDueInNext3BusinessDays = await context.Pqrs.CountAsync(p => (p.Status == PqrsStatus.Radicada || p.Status == PqrsStatus.EnTramite)
                                                                               && p.DueDate >= today && p.DueDate <= dueLimit, cancellationToken),

                OpenTickets = await context.SupportTickets.CountAsync(t => t.Status == TicketStatus.Abierto || t.Status == TicketStatus.EnProgreso || t.Status == TicketStatus.EsperandoUsuario, cancellationToken),
                OverdueTickets = await context.SupportTickets.CountAsync(t => (t.Status == TicketStatus.Abierto || t.Status == TicketStatus.EnProgreso || t.Status == TicketStatus.EsperandoUsuario)
                                                                             && t.DueAt < now, cancellationToken),
                UnassignedTickets = await context.SupportTickets.CountAsync(t => t.AssignedToId == null && t.Status != TicketStatus.Resuelto && t.Status != TicketStatus.Cerrado, cancellationToken)
            };

            var roles = await context.UserRoles.GroupBy(ur => ur.RolId).Select(g => new { g.Key, Count = g.Select(x => x.UserId).Distinct().Count() }).ToListAsync(cancellationToken);
            dto.UsersByRole = roles.ToDictionary(r => AuthRoles.FromRoleId(r.Key) ?? r.Key.ToString(), r => r.Count);

            var pqrsByStatus = await context.Pqrs.GroupBy(p => p.Status).Select(g => new { g.Key, Count = g.Count() }).ToListAsync(cancellationToken);
            dto.PqrsByStatus = pqrsByStatus.ToDictionary(x => x.Key.ToString(), x => x.Count);

            var pqrsByType = await context.Pqrs.GroupBy(p => p.Type).Select(g => new { g.Key, Count = g.Count() }).ToListAsync(cancellationToken);
            dto.PqrsByType = pqrsByType.ToDictionary(x => x.Key.ToString(), x => x.Count);

            var ticketsByStatus = await context.SupportTickets.GroupBy(t => t.Status).Select(g => new { g.Key, Count = g.Count() }).ToListAsync(cancellationToken);
            dto.TicketsByStatus = ticketsByStatus.ToDictionary(x => x.Key.ToString(), x => x.Count);

            var ticketsByPriority = await context.SupportTickets
                .Where(t => t.Status != TicketStatus.Resuelto && t.Status != TicketStatus.Cerrado)
                .GroupBy(t => t.Priority).Select(g => new { g.Key, Count = g.Count() }).ToListAsync(cancellationToken);
            dto.OpenTicketsByPriority = ticketsByPriority.ToDictionary(x => x.Key.ToString(), x => x.Count);

            return ResponseContract<BackOfficeDashboardDto>.Ok(dto);
        }
    }
}
