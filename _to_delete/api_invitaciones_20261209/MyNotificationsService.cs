using BocciaCoaching.Data;
using BocciaCoaching.Models.DTO.General;
using BocciaCoaching.Models.DTO.Notification;
using BocciaCoaching.Models.Entities;
using BocciaCoaching.Services.Interfaces;
using BocciaCoaching.Utils;
using Microsoft.EntityFrameworkCore;

namespace BocciaCoaching.Services.Notifications
{
    /// <summary>
    /// ES: Bandeja de notificaciones del usuario autenticado: listar (con filtros), contador de
    /// no leídas, marcar como leída(s), borrar y responder invitaciones a equipos.
    /// </summary>
    public interface IMyNotificationsService
    {
        Task<ResponseContract<MyNotificationsPageDto>> ListAsync(Guid userId, bool unreadOnly, string? kind, int page, int pageSize, CancellationToken ct = default);
        Task<ResponseContract<UnreadCountDto>> UnreadCountAsync(Guid userId, CancellationToken ct = default);
        Task<ResponseContract<UnreadCountDto>> MarkReadAsync(Guid userId, Guid id, CancellationToken ct = default);
        Task<ResponseContract<UnreadCountDto>> MarkAllReadAsync(Guid userId, CancellationToken ct = default);
        Task<ResponseContract<UnreadCountDto>> DeleteAsync(Guid userId, Guid id, CancellationToken ct = default);
        Task<ResponseContract<MyNotificationDto>> AcceptInvitationAsync(Guid userId, Guid id, CancellationToken ct = default);
        Task<ResponseContract<MyNotificationDto>> DeclineInvitationAsync(Guid userId, Guid id, CancellationToken ct = default);
    }

    public sealed class MyNotificationsService(
        ApplicationDbContext context,
        ITeamService teams,
        INotifier notifier,
        ILogger<MyNotificationsService> logger) : IMyNotificationsService
    {
        private IQueryable<NotificationMessage> Inbox(Guid userId) =>
            context.NotificationMessage.Where(m => m.ReceiverId == userId && m.HiddenAt == null);

        public async Task<ResponseContract<MyNotificationsPageDto>> ListAsync(
            Guid userId, bool unreadOnly, string? kind, int page, int pageSize, CancellationToken ct = default)
        {
            page = Math.Max(1, page);
            pageSize = Math.Clamp(pageSize, 1, 100);
            var q = Inbox(userId).AsNoTracking();
            if (unreadOnly) q = q.Where(m => m.ReadAt == null);
            if (!string.IsNullOrWhiteSpace(kind))
            {
                var k = kind.Trim().ToLowerInvariant();
                var typeId = NotificationKinds.TypeId(k);
                q = q.Where(m => m.Kind == k || (m.Kind == null && m.NotificationTypeId == typeId));
            }

            var total = await q.CountAsync(ct);
            var rows = await q
                .OrderByDescending(m => m.CreatedAt ?? DateTime.MinValue)
                .Skip((page - 1) * pageSize)
                .Take(pageSize)
                .Select(m => new
                {
                    m.NotificationMessageId,
                    m.Kind,
                    m.Title,
                    m.Message,
                    TypeName = m.NotificationType.Name,
                    m.NotificationTypeId,
                    m.ReferenceId,
                    m.Target,
                    m.SenderId,
                    SenderFirst = m.Sender.FirstName,
                    SenderLast = m.Sender.LastName,
                    SenderImage = m.Sender.Image,
                    m.CreatedAt,
                    m.ReadAt,
                    m.Status,
                })
                .ToListAsync(ct);

            var unread = await Inbox(userId).CountAsync(m => m.ReadAt == null, ct);
            return ResponseContract<MyNotificationsPageDto>.Ok(new MyNotificationsPageDto
            {
                Total = total,
                UnreadCount = unread,
                Page = page,
                PageSize = pageSize,
                Items = rows.Select(r =>
                {
                    var k = r.Kind ?? NotificationKinds.FromType(r.NotificationTypeId, r.Message);
                    return new MyNotificationDto
                    {
                        NotificationId = r.NotificationMessageId,
                        Kind = k,
                        Title = string.IsNullOrWhiteSpace(r.Title) ? NotificationKinds.DefaultTitle(k) : r.Title!,
                        Message = r.Message ?? string.Empty,
                        TypeName = r.TypeName,
                        ReferenceId = r.ReferenceId,
                        Target = r.Target,
                        SenderId = r.SenderId,
                        SenderName = $"{r.SenderFirst} {r.SenderLast}".Trim() is { Length: > 0 } n ? n : null,
                        // Las fotos de perfil en base64 pueden ser enormes: solo se envían rutas o URLs.
                        SenderImage = r.SenderImage is { Length: < 600 } img ? img : null,
                        CreatedAt = r.CreatedAt is { } c ? DateTime.SpecifyKind(c, DateTimeKind.Utc) : null,
                        ReadAt = r.ReadAt is { } ra ? DateTime.SpecifyKind(ra, DateTimeKind.Utc) : null,
                        IsRead = r.ReadAt != null,
                        CanRespond = k == NotificationKinds.Invitation && r.ReadAt == null && r.Status != false && r.ReferenceId != null,
                    };
                }).ToList(),
            });
        }

        public async Task<ResponseContract<UnreadCountDto>> UnreadCountAsync(Guid userId, CancellationToken ct = default) =>
            ResponseContract<UnreadCountDto>.Ok(new UnreadCountDto
            {
                UnreadCount = await Inbox(userId).CountAsync(m => m.ReadAt == null, ct),
                LatestAt = await Inbox(userId).MaxAsync(m => (DateTime?)m.CreatedAt, ct),
            });

        public async Task<ResponseContract<UnreadCountDto>> MarkReadAsync(Guid userId, Guid id, CancellationToken ct = default)
        {
            var n = await Inbox(userId).FirstOrDefaultAsync(m => m.NotificationMessageId == id, ct);
            if (n is null) return ResponseContract<UnreadCountDto>.NotFound("La notificación no existe.");
            n.ReadAt ??= DateTime.UtcNow;
            await context.SaveChangesAsync(ct);
            return await UnreadCountAsync(userId, ct);
        }

        public async Task<ResponseContract<UnreadCountDto>> MarkAllReadAsync(Guid userId, CancellationToken ct = default)
        {
            var now = DateTime.UtcNow;
            // Las invitaciones pendientes quedan sin leer hasta que se respondan.
            await Inbox(userId)
                .Where(m => m.ReadAt == null &&
                            !(m.NotificationTypeId == WellKnownIds.NotificationTypeTeamInvitation && m.Status != false))
                .ExecuteUpdateAsync(s => s.SetProperty(m => m.ReadAt, now), ct);
            return await UnreadCountAsync(userId, ct);
        }

        public async Task<ResponseContract<UnreadCountDto>> DeleteAsync(Guid userId, Guid id, CancellationToken ct = default)
        {
            var n = await Inbox(userId).FirstOrDefaultAsync(m => m.NotificationMessageId == id, ct);
            if (n is null) return ResponseContract<UnreadCountDto>.NotFound("La notificación no existe.");
            n.HiddenAt = DateTime.UtcNow;
            n.ReadAt ??= n.HiddenAt;
            await context.SaveChangesAsync(ct);
            return await UnreadCountAsync(userId, ct);
        }

        public async Task<ResponseContract<MyNotificationDto>> AcceptInvitationAsync(Guid userId, Guid id, CancellationToken ct = default)
        {
            var (n, error) = await PendingInvitationAsync(userId, id, ct);
            if (n is null) return error!;
            var add = await teams.AddTeamMemberAsync(n.ReferenceId!.Value, userId, ct);
            if (!add.Success)
                return ResponseContract<MyNotificationDto>.Fail(add.Message ?? "No se pudo agregar al equipo.");

            n.Status = false;
            n.ReadAt = DateTime.UtcNow;
            await context.SaveChangesAsync(ct);
            await AnswerToCoachAsync(n, userId, accepted: true, ct);
            return await OneAsync(userId, id, "¡Ya eres parte del equipo!", ct);
        }

        public async Task<ResponseContract<MyNotificationDto>> DeclineInvitationAsync(Guid userId, Guid id, CancellationToken ct = default)
        {
            var (n, error) = await PendingInvitationAsync(userId, id, ct);
            if (n is null) return error!;
            n.Status = false;
            n.ReadAt = DateTime.UtcNow;
            await context.SaveChangesAsync(ct);
            await AnswerToCoachAsync(n, userId, accepted: false, ct);
            return await OneAsync(userId, id, "Invitación rechazada.", ct);
        }

        // ── Utilidades ─────────────────────────────────────────────────

        private async Task<(NotificationMessage?, ResponseContract<MyNotificationDto>?)> PendingInvitationAsync(
            Guid userId, Guid id, CancellationToken ct)
        {
            var n = await Inbox(userId).FirstOrDefaultAsync(m => m.NotificationMessageId == id, ct);
            if (n is null) return (null, ResponseContract<MyNotificationDto>.NotFound("La notificación no existe."));
            if (n.NotificationTypeId != WellKnownIds.NotificationTypeTeamInvitation || n.ReferenceId is null)
                return (null, ResponseContract<MyNotificationDto>.Invalid("Esta notificación no es una invitación a un equipo."));
            if (n.Status == false || n.ReadAt != null)
                return (null, ResponseContract<MyNotificationDto>.Invalid("Esta invitación ya fue respondida."));
            return (n, null);
        }

        private async Task AnswerToCoachAsync(NotificationMessage invitation, Guid athleteId, bool accepted, CancellationToken ct)
        {
            try
            {
                var athlete = await Notifier.NameAsync(context, athleteId, ct) ?? "Un atleta";
                var team = await context.Teams.AsNoTracking()
                    .Where(t => t.TeamId == invitation.ReferenceId)
                    .Select(t => t.NameTeam)
                    .FirstOrDefaultAsync(ct) ?? "tu equipo";
                await notifier.NotifyAsync(invitation.SenderId, athleteId, NotificationKinds.Team,
                    accepted ? $"{athlete} se unió al equipo" : $"{athlete} rechazó la invitación",
                    accepted
                        ? $"{athlete} aceptó la invitación y ya hace parte de {team}."
                        : $"{athlete} no aceptó la invitación a {team}.",
                    invitation.ReferenceId, ct,
                    invitation.ReferenceId is { } teamRef ? NotificationTargets.Team(teamRef) : null);
            }
            catch (Exception e)
            {
                logger.LogWarning(e, "No se pudo avisar al entrenador de la respuesta a la invitación {Id}", invitation.NotificationMessageId);
            }
        }

        private async Task<ResponseContract<MyNotificationDto>> OneAsync(Guid userId, Guid id, string message, CancellationToken ct)
        {
            var page = await ListAsync(userId, false, null, 1, 100, ct);
            var item = page.Data?.Items.FirstOrDefault(i => i.NotificationId == id);
            return item is null
                ? ResponseContract<MyNotificationDto>.Ok(new MyNotificationDto { NotificationId = id, IsRead = true }, message)
                : ResponseContract<MyNotificationDto>.Ok(item, message);
        }
    }
}
