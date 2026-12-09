using System.Net.Mail;
using System.Security.Cryptography;
using BocciaCoaching.Data;
using BocciaCoaching.Models.DTO.Email;
using BocciaCoaching.Models.DTO.General;
using BocciaCoaching.Models.DTO.Notification;
using BocciaCoaching.Models.Entities;
using BocciaCoaching.Services.Interfaces;
using BocciaCoaching.Utils;
using Microsoft.EntityFrameworkCore;

namespace BocciaCoaching.Services.Notifications
{
    /// <summary>
    /// ES: Invitaciones a un equipo por correo, tenga o no cuenta el deportista.
    /// - Con cuenta: crea la notificación de invitación (push incluido) y envía el correo.
    /// - Sin cuenta: guarda una invitación pendiente y envía un correo para crear la cuenta.
    ///   Al registrarse o iniciar sesión con ese correo (o con el enlace del correo), la invitación
    ///   pasa a sus notificaciones para aceptarla o rechazarla como cualquier otra.
    /// </summary>
    public interface ITeamInvitationService
    {
        Task<ResponseContract<TeamInvitationResultDto>> InviteAsync(Guid coachId, Guid teamId, InviteToTeamDto dto, CancellationToken ct = default);
        Task<ResponseContract<List<TeamPendingInvitationDto>>> ListPendingAsync(Guid coachId, Guid teamId, CancellationToken ct = default);
        Task<ResponseContract<TeamInvitationResultDto>> ResendAsync(Guid coachId, Guid teamId, Guid invitationId, CancellationToken ct = default);
        Task<ResponseContract<bool>> CancelAsync(Guid coachId, Guid teamId, Guid invitationId, CancellationToken ct = default);
        Task<ResponseContract<PublicTeamInvitationDto>> GetByTokenAsync(string token, CancellationToken ct = default);
        Task<ResponseContract<int>> ClaimTokenAsync(Guid userId, string token, CancellationToken ct = default);

        /// <summary>
        /// ES: Pasa a las notificaciones del usuario las invitaciones pendientes de su correo
        /// (y la del enlace, si trae <paramref name="token"/>). Nunca lanza excepciones.
        /// </summary>
        Task<int> ClaimPendingAsync(Guid userId, string? email, string? token = null, CancellationToken ct = default);

        /// <summary>ES: Igual que <see cref="ClaimPendingAsync"/> para una cuenta recién creada (se busca por correo). Nunca lanza.</summary>
        Task<int> ClaimForNewAccountAsync(string email, string? token, CancellationToken ct = default);
    }

    public sealed class TeamInvitationService(
        ApplicationDbContext context,
        IEmailService email,
        INotifier notifier,
        IConfiguration configuration,
        ILogger<TeamInvitationService> logger) : ITeamInvitationService
    {
        /// <summary>ES: Días que sigue vigente una invitación a un correo sin cuenta (se renueva al reenviar).</summary>
        public const int ExpiryDays = 30;
        /// <summary>ES: Espera mínima entre dos correos de la misma invitación.</summary>
        private static readonly TimeSpan ResendCooldown = TimeSpan.FromMinutes(2);
        /// <summary>ES: Máximo de correos de invitación a cuentas nuevas por entrenador en 24 h (anti-spam).</summary>
        private const int DailyEmailLimit = 60;
        /// <summary>ES: URL de la app web si no hay App:WebUrl configurada.</summary>
        private const string DefaultWebUrl = "https://app-bocciacoaching.onrender.com/";

        // ── Invitar ─────────────────────────────────────────────────────

        public async Task<ResponseContract<TeamInvitationResultDto>> InviteAsync(
            Guid coachId, Guid teamId, InviteToTeamDto dto, CancellationToken ct = default)
        {
            var address = NormalizeEmail(dto.Email);
            if (address is null)
                return ResponseContract<TeamInvitationResultDto>.Invalid("El correo no es válido.");

            var team = await TeamFor(coachId, teamId, ct);
            if (team is null)
                return ResponseContract<TeamInvitationResultDto>.NotFound("El equipo no existe o no es tuyo.");

            var coachName = await Notifier.NameAsync(context, coachId, ct) ?? "Tu entrenador";
            var message = Clean(dto.Message, 300);
            var now = DateTime.UtcNow;

            var user = await context.Users.AsNoTracking()
                .Where(u => u.Email != null && u.Email.ToLower() == address)
                .Select(u => new { u.UserId, u.FirstName, u.LastName })
                .FirstOrDefaultAsync(ct);

            // ── Ya tiene cuenta: invitación en sus notificaciones ──
            if (user is not null)
            {
                if (user.UserId == coachId)
                    return ResponseContract<TeamInvitationResultDto>.Invalid("No puedes invitarte a ti mismo.");
                var athleteName = $"{user.FirstName} {user.LastName}".Trim();
                if (await IsMemberAsync(teamId, user.UserId, ct))
                    return ResponseContract<TeamInvitationResultDto>.Conflict(
                        $"{(athleteName.Length > 0 ? athleteName : address)} ya hace parte de {team}.");

                var notificationId = await PutInInboxAsync(teamId, coachId, user.UserId, team, coachName, message, now, ct);
                var sent = await SendEmailAsync(address, athleteName, team, coachName, message, hasAccount: true,
                    WebLink(("nk", NotificationKinds.Invitation), ("nid", notificationId.ToString()), ("nr", teamId.ToString())), null);
                return ResponseContract<TeamInvitationResultDto>.Ok(new TeamInvitationResultDto
                {
                    Status = "sent",
                    HasAccount = true,
                    Email = address,
                    AthleteName = athleteName.Length > 0 ? athleteName : null,
                    InvitationId = notificationId,
                    EmailSent = sent,
                }, $"Invitación enviada. {(athleteName.Length > 0 ? athleteName : address)} la verá en sus notificaciones.");
            }

            // ── Sin cuenta: invitación pendiente + correo para crearla ──
            var pending = await context.TeamEmailInvitations.AsNoTracking()
                .FirstOrDefaultAsync(i => i.TeamId == teamId && i.Email == address && i.ClaimedAt == null && i.CancelledAt == null, ct);
            var name = Clean(dto.Name, 100) ?? pending?.Name;

            if (pending is not null && now - pending.LastSentAt < ResendCooldown)
                return ResponseContract<TeamInvitationResultDto>.Ok(
                    PendingResult(pending.TeamEmailInvitationId, address, name, emailSent: false),
                    $"Ya le enviamos la invitación a {address} hace un momento.");

            var sentToday = await context.TeamEmailInvitations.AsNoTracking()
                .CountAsync(i => i.CoachId == coachId && i.LastSentAt >= now.AddDays(-1), ct);
            if (sentToday >= DailyEmailLimit)
                return ResponseContract<TeamInvitationResultDto>.Invalid(
                    "Enviaste muchas invitaciones hoy. Vuelve a intentarlo mañana.");

            Guid id;
            string token;
            if (pending is null)
            {
                var invitation = new TeamEmailInvitation
                {
                    TeamEmailInvitationId = Guid.NewGuid(),
                    TeamId = teamId,
                    CoachId = coachId,
                    Email = address,
                    Name = name,
                    Message = message,
                    Token = NewToken(),
                    CreatedAt = now,
                    ExpiresAt = now.AddDays(ExpiryDays),
                    LastSentAt = now,
                    SentCount = 1,
                };
                context.TeamEmailInvitations.Add(invitation);
                await context.SaveChangesAsync(ct);
                id = invitation.TeamEmailInvitationId;
                token = invitation.Token;
            }
            else
            {
                id = pending.TeamEmailInvitationId;
                token = pending.Token;
                // ExecuteUpdate: no depende del conteo de filas afectadas (evita 409 en MySQL de Hostinger).
                await context.TeamEmailInvitations
                    .Where(i => i.TeamEmailInvitationId == id)
                    .ExecuteUpdateAsync(s => s
                        .SetProperty(i => i.CoachId, coachId)
                        .SetProperty(i => i.Name, name)
                        .SetProperty(i => i.Message, message)
                        .SetProperty(i => i.ExpiresAt, now.AddDays(ExpiryDays))
                        .SetProperty(i => i.LastSentAt, now)
                        .SetProperty(i => i.SentCount, i => i.SentCount + 1), ct);
            }

            var emailSent = await SendEmailAsync(address, name, team, coachName, message, hasAccount: false,
                WebLink(("invite", token)), now.AddDays(ExpiryDays));
            return ResponseContract<TeamInvitationResultDto>.Ok(
                PendingResult(id, address, name, emailSent),
                emailSent
                    ? $"{address} aún no tiene cuenta. Le enviamos un correo para que la cree; al hacerlo verá la invitación en sus notificaciones."
                    : $"Guardamos la invitación, pero no se pudo enviar el correo a {address}. Intenta reenviarla.");
        }

        // ── Pendientes del equipo ──────────────────────────────────────

        public async Task<ResponseContract<List<TeamPendingInvitationDto>>> ListPendingAsync(
            Guid coachId, Guid teamId, CancellationToken ct = default)
        {
            if (await TeamFor(coachId, teamId, ct) is null)
                return ResponseContract<List<TeamPendingInvitationDto>>.NotFound("El equipo no existe o no es tuyo.");
            var now = DateTime.UtcNow;

            var byEmail = await context.TeamEmailInvitations.AsNoTracking()
                .Where(i => i.TeamId == teamId && i.ClaimedAt == null && i.CancelledAt == null)
                .Select(i => new TeamPendingInvitationDto
                {
                    InvitationId = i.TeamEmailInvitationId,
                    Email = i.Email,
                    Name = i.Name,
                    HasAccount = false,
                    SentAt = i.LastSentAt,
                    ExpiresAt = i.ExpiresAt,
                    Expired = i.ExpiresAt <= now,
                    SentCount = i.SentCount,
                })
                .ToListAsync(ct);

            var inApp = await PendingInbox(teamId).AsNoTracking()
                .Select(m => new
                {
                    m.NotificationMessageId,
                    m.Receiver.Email,
                    m.Receiver.FirstName,
                    m.Receiver.LastName,
                    m.CreatedAt,
                })
                .ToListAsync(ct);

            var list = byEmail
                .Concat(inApp.Select(m => new TeamPendingInvitationDto
                {
                    InvitationId = m.NotificationMessageId,
                    Email = m.Email ?? string.Empty,
                    Name = $"{m.FirstName} {m.LastName}".Trim() is { Length: > 0 } n ? n : null,
                    HasAccount = true,
                    SentAt = m.CreatedAt ?? now,
                    SentCount = 1,
                }))
                .Select(d =>
                {
                    d.SentAt = DateTime.SpecifyKind(d.SentAt, DateTimeKind.Utc);
                    if (d.ExpiresAt is { } e) d.ExpiresAt = DateTime.SpecifyKind(e, DateTimeKind.Utc);
                    return d;
                })
                .OrderByDescending(d => d.SentAt)
                .ToList();
            return ResponseContract<List<TeamPendingInvitationDto>>.Ok(list);
        }

        public async Task<ResponseContract<TeamInvitationResultDto>> ResendAsync(
            Guid coachId, Guid teamId, Guid invitationId, CancellationToken ct = default)
        {
            var team = await TeamFor(coachId, teamId, ct);
            if (team is null)
                return ResponseContract<TeamInvitationResultDto>.NotFound("El equipo no existe o no es tuyo.");
            var coachName = await Notifier.NameAsync(context, coachId, ct) ?? "Tu entrenador";
            var now = DateTime.UtcNow;

            var byEmail = await context.TeamEmailInvitations.AsNoTracking()
                .FirstOrDefaultAsync(i => i.TeamEmailInvitationId == invitationId && i.TeamId == teamId, ct);
            if (byEmail is not null)
            {
                if (byEmail.ClaimedAt is not null || byEmail.CancelledAt is not null)
                    return ResponseContract<TeamInvitationResultDto>.Invalid("Esta invitación ya no está pendiente.");
                // Si mientras tanto creó la cuenta, la invitación pasa a sus notificaciones.
                var userId = await context.Users.AsNoTracking()
                    .Where(u => u.Email != null && u.Email.ToLower() == byEmail.Email)
                    .Select(u => (Guid?)u.UserId).FirstOrDefaultAsync(ct);
                if (userId is { } uid)
                {
                    await ClaimPendingAsync(uid, byEmail.Email, null, ct);
                    return await InviteAsync(coachId, teamId, new InviteToTeamDto { Email = byEmail.Email, Message = byEmail.Message }, ct);
                }
                if (now - byEmail.LastSentAt < ResendCooldown)
                    return ResponseContract<TeamInvitationResultDto>.Ok(
                        PendingResult(byEmail.TeamEmailInvitationId, byEmail.Email, byEmail.Name, emailSent: false),
                        "Ya la reenviaste hace un momento. Espera unos minutos.");

                await context.TeamEmailInvitations
                    .Where(i => i.TeamEmailInvitationId == invitationId)
                    .ExecuteUpdateAsync(s => s
                        .SetProperty(i => i.ExpiresAt, now.AddDays(ExpiryDays))
                        .SetProperty(i => i.LastSentAt, now)
                        .SetProperty(i => i.SentCount, i => i.SentCount + 1), ct);
                var sent = await SendEmailAsync(byEmail.Email, byEmail.Name, team, coachName, byEmail.Message, hasAccount: false,
                    WebLink(("invite", byEmail.Token)), now.AddDays(ExpiryDays));
                return ResponseContract<TeamInvitationResultDto>.Ok(
                    PendingResult(byEmail.TeamEmailInvitationId, byEmail.Email, byEmail.Name, sent),
                    sent ? $"Invitación reenviada a {byEmail.Email}." : "No se pudo enviar el correo. Inténtalo más tarde.");
            }

            var inbox = await PendingInbox(teamId).AsNoTracking()
                .Where(m => m.NotificationMessageId == invitationId)
                .Select(m => new { m.NotificationMessageId, m.ReceiverId, m.Receiver.Email, m.Receiver.FirstName, m.Receiver.LastName, m.Message, m.CreatedAt })
                .FirstOrDefaultAsync(ct);
            if (inbox is null)
                return ResponseContract<TeamInvitationResultDto>.NotFound("La invitación no existe o ya fue respondida.");
            if (inbox.CreatedAt is { } created && now - created < ResendCooldown)
                return ResponseContract<TeamInvitationResultDto>.Ok(new TeamInvitationResultDto
                {
                    Status = "sent", HasAccount = true, Email = inbox.Email ?? string.Empty, InvitationId = inbox.NotificationMessageId,
                }, "Ya la reenviaste hace un momento. Espera unos minutos.");

            // Vuelve a ponerla arriba en sus notificaciones.
            await context.NotificationMessage
                .Where(m => m.NotificationMessageId == invitationId)
                .ExecuteUpdateAsync(s => s.SetProperty(m => m.CreatedAt, now), ct);
            var name = $"{inbox.FirstName} {inbox.LastName}".Trim();
            var emailSent = !string.IsNullOrWhiteSpace(inbox.Email) && await SendEmailAsync(inbox.Email!, name, team, coachName, null,
                hasAccount: true, WebLink(("nk", NotificationKinds.Invitation), ("nid", invitationId.ToString()), ("nr", teamId.ToString())), null);
            return ResponseContract<TeamInvitationResultDto>.Ok(new TeamInvitationResultDto
            {
                Status = "sent",
                HasAccount = true,
                Email = inbox.Email ?? string.Empty,
                AthleteName = name.Length > 0 ? name : null,
                InvitationId = invitationId,
                EmailSent = emailSent,
            }, "Le recordamos la invitación.");
        }

        public async Task<ResponseContract<bool>> CancelAsync(Guid coachId, Guid teamId, Guid invitationId, CancellationToken ct = default)
        {
            if (await TeamFor(coachId, teamId, ct) is null)
                return ResponseContract<bool>.NotFound("El equipo no existe o no es tuyo.");
            var now = DateTime.UtcNow;

            var byEmail = await context.TeamEmailInvitations
                .Where(i => i.TeamEmailInvitationId == invitationId && i.TeamId == teamId && i.ClaimedAt == null && i.CancelledAt == null)
                .ExecuteUpdateAsync(s => s.SetProperty(i => i.CancelledAt, now), ct);
            if (byEmail > 0) return ResponseContract<bool>.Ok(true, "Invitación cancelada.");

            var inbox = await PendingInbox(teamId)
                .Where(m => m.NotificationMessageId == invitationId)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(m => m.Status, false)
                    .SetProperty(m => m.ReadAt, now)
                    .SetProperty(m => m.HiddenAt, now), ct);
            return inbox > 0
                ? ResponseContract<bool>.Ok(true, "Invitación cancelada.")
                : ResponseContract<bool>.NotFound("La invitación no existe o ya fue respondida.");
        }

        // ── Enlace del correo ──────────────────────────────────────────

        public async Task<ResponseContract<PublicTeamInvitationDto>> GetByTokenAsync(string token, CancellationToken ct = default)
        {
            token = (token ?? string.Empty).Trim();
            if (token.Length is < 16 or > 64)
                return ResponseContract<PublicTeamInvitationDto>.NotFound("La invitación no existe.");
            var i = await context.TeamEmailInvitations.AsNoTracking()
                .Where(x => x.Token == token)
                .Select(x => new { x.Email, x.Name, x.TeamId, x.CoachId, x.ClaimedAt, x.CancelledAt, x.ExpiresAt })
                .FirstOrDefaultAsync(ct);
            if (i is null) return ResponseContract<PublicTeamInvitationDto>.NotFound("La invitación no existe.");

            var team = await context.Teams.AsNoTracking().Where(t => t.TeamId == i.TeamId)
                .Select(t => t.NameTeam).FirstOrDefaultAsync(ct);
            return ResponseContract<PublicTeamInvitationDto>.Ok(new PublicTeamInvitationDto
            {
                Email = i.Email,
                Name = i.Name,
                TeamName = string.IsNullOrWhiteSpace(team) ? "un equipo" : team!,
                CoachName = await Notifier.NameAsync(context, i.CoachId, ct) ?? "Tu entrenador",
                Status = i.ClaimedAt is not null ? "claimed"
                    : i.CancelledAt is not null ? "cancelled"
                    : i.ExpiresAt <= DateTime.UtcNow ? "expired"
                    : "pending",
            });
        }

        public async Task<ResponseContract<int>> ClaimTokenAsync(Guid userId, string token, CancellationToken ct = default)
        {
            token = (token ?? string.Empty).Trim();
            var now = DateTime.UtcNow;
            var exists = token.Length >= 16 && await context.TeamEmailInvitations.AsNoTracking()
                .AnyAsync(i => i.Token == token && i.ClaimedAt == null && i.CancelledAt == null && i.ExpiresAt > now, ct);
            if (!exists)
                return ResponseContract<int>.NotFound("La invitación ya no está disponible.");
            var count = await ClaimPendingAsync(userId, null, token, ct);
            return count > 0
                ? ResponseContract<int>.Ok(count, "Tienes una invitación a un equipo. Acéptala desde tus notificaciones.")
                : ResponseContract<int>.Ok(0, "La invitación ya estaba en tus notificaciones.");
        }

        public async Task<int> ClaimPendingAsync(Guid userId, string? email, string? token = null, CancellationToken ct = default)
        {
            if (userId == Guid.Empty) return 0;
            try
            {
                var address = NormalizeEmail(email) ?? NormalizeEmail(await context.Users.AsNoTracking()
                    .Where(u => u.UserId == userId).Select(u => u.Email).FirstOrDefaultAsync(ct));
                token = string.IsNullOrWhiteSpace(token) ? null : token.Trim();
                if (address is null && token is null) return 0;

                var now = DateTime.UtcNow;
                var invitations = await context.TeamEmailInvitations.AsNoTracking()
                    .Where(i => i.ClaimedAt == null && i.CancelledAt == null && i.ExpiresAt > now &&
                                ((address != null && i.Email == address) || (token != null && i.Token == token)))
                    .ToListAsync(ct);
                if (invitations.Count == 0) return 0;

                var claimed = 0;
                foreach (var inv in invitations)
                {
                    // Marca primero con condición: si dos peticiones llegan a la vez, solo una la convierte.
                    var won = await context.TeamEmailInvitations
                        .Where(i => i.TeamEmailInvitationId == inv.TeamEmailInvitationId && i.ClaimedAt == null)
                        .ExecuteUpdateAsync(s => s
                            .SetProperty(i => i.ClaimedAt, now)
                            .SetProperty(i => i.ClaimedUserId, userId), ct);
                    if (won == 0 || inv.CoachId == userId || await IsMemberAsync(inv.TeamId, userId, ct)) continue;

                    var team = await context.Teams.AsNoTracking().Where(t => t.TeamId == inv.TeamId)
                        .Select(t => t.NameTeam).FirstOrDefaultAsync(ct);
                    if (team is null) continue; // el equipo ya no existe
                    var teamName = string.IsNullOrWhiteSpace(team) ? "el equipo" : team;
                    var coachName = await Notifier.NameAsync(context, inv.CoachId, ct) ?? "Tu entrenador";
                    await PutInInboxAsync(inv.TeamId, inv.CoachId, userId, teamName, coachName, inv.Message, now, ct);
                    claimed++;

                    var athlete = await Notifier.NameAsync(context, userId, ct) ?? inv.Email;
                    await notifier.NotifyAsync(inv.CoachId, userId, NotificationKinds.Team,
                        $"{athlete} creó su cuenta",
                        $"{athlete} ya tiene cuenta y recibió tu invitación a {teamName}. Te avisaremos cuando la acepte.",
                        inv.TeamId, ct, NotificationTargets.Team(inv.TeamId));
                }
                return claimed;
            }
            catch (Exception e)
            {
                logger.LogWarning(e, "No se pudieron reclamar las invitaciones por correo del usuario {UserId}", userId);
                return 0;
            }
        }

        public async Task<int> ClaimForNewAccountAsync(string email, string? token, CancellationToken ct = default)
        {
            try
            {
                var address = NormalizeEmail(email);
                if (address is null) return 0;
                var userId = await context.Users.AsNoTracking()
                    .Where(u => u.Email != null && u.Email.ToLower() == address)
                    .Select(u => (Guid?)u.UserId)
                    .FirstOrDefaultAsync(ct);
                return userId is { } id ? await ClaimPendingAsync(id, address, token, ct) : 0;
            }
            catch (Exception e)
            {
                logger.LogWarning(e, "No se pudieron reclamar las invitaciones de la cuenta nueva {Email}", email);
                return 0;
            }
        }

        // ── Utilidades ─────────────────────────────────────────────────

        /// <summary>ES: Nombre del equipo si el entrenador lo dirige (dueño o entrenador miembro); null si no.</summary>
        private async Task<string?> TeamFor(Guid coachId, Guid teamId, CancellationToken ct)
        {
            var team = await context.Teams.AsNoTracking()
                .Where(t => t.TeamId == teamId && t.Status != false &&
                            (t.CoachId == coachId ||
                             context.TeamsUsers.Any(c => c.TeamId == t.TeamId && c.UserId == coachId && c.Status)))
                .Select(t => new { t.NameTeam })
                .FirstOrDefaultAsync(ct);
            return team is null ? null : string.IsNullOrWhiteSpace(team.NameTeam) ? "el equipo" : team.NameTeam!;
        }

        private Task<bool> IsMemberAsync(Guid teamId, Guid userId, CancellationToken ct) =>
            context.TeamsUsers.AsNoTracking().AnyAsync(tu => tu.TeamId == teamId && tu.UserId == userId && tu.Status, ct);

        /// <summary>ES: Invitaciones del equipo en la app que siguen sin responder.</summary>
        private IQueryable<NotificationMessage> PendingInbox(Guid teamId) =>
            context.NotificationMessage.Where(m =>
                m.NotificationTypeId == WellKnownIds.NotificationTypeTeamInvitation &&
                m.ReferenceId == teamId && m.Status != false && m.ReadAt == null && m.HiddenAt == null);

        /// <summary>
        /// ES: Crea la notificación de invitación (el interceptor de push la envía al celular) o, si ya
        /// hay una sin responder para ese equipo, la vuelve a poner arriba en vez de duplicarla.
        /// </summary>
        private async Task<Guid> PutInInboxAsync(Guid teamId, Guid coachId, Guid userId, string team, string coachName,
            string? custom, DateTime now, CancellationToken ct)
        {
            var text = $"{coachName} te invitó a unirte a {team}." +
                       (custom is null ? " Acepta la invitación para formar parte del equipo." : $"\n\n“{custom}”");
            var existing = await PendingInbox(teamId).AsNoTracking()
                .Where(m => m.ReceiverId == userId)
                .Select(m => (Guid?)m.NotificationMessageId)
                .FirstOrDefaultAsync(ct);
            if (existing is { } id)
            {
                await context.NotificationMessage
                    .Where(m => m.NotificationMessageId == id)
                    .ExecuteUpdateAsync(s => s
                        .SetProperty(m => m.CreatedAt, now)
                        .SetProperty(m => m.SenderId, coachId)
                        .SetProperty(m => m.Message, text), ct);
                return id;
            }

            var n = new NotificationMessage
            {
                NotificationMessageId = Guid.NewGuid(),
                ReceiverId = userId,
                SenderId = coachId,
                NotificationTypeId = WellKnownIds.NotificationTypeTeamInvitation,
                Kind = NotificationKinds.Invitation,
                Title = $"Invitación a {team}".Length > 150 ? $"Invitación a {team}"[..150] : $"Invitación a {team}",
                Message = text,
                ReferenceId = teamId,
                Status = true,
                CreatedAt = now,
            };
            context.NotificationMessage.Add(n);
            await context.SaveChangesAsync(ct);
            return n.NotificationMessageId;
        }

        private async Task<bool> SendEmailAsync(string to, string? name, string team, string coachName, string? message,
            bool hasAccount, string link, DateTime? expiresAt)
        {
            try
            {
                return await email.SendTeamInvitationEmailAsync(new TeamInvitationEmailDto
                {
                    ToEmail = to,
                    AthleteName = string.IsNullOrWhiteSpace(name) ? string.Empty : name!,
                    TeamName = team,
                    CoachName = coachName,
                    InvitationLink = link,
                    HasAccount = hasAccount,
                    Message = message,
                    ExpiresAt = expiresAt,
                });
            }
            catch (Exception e)
            {
                logger.LogWarning(e, "No se pudo enviar el correo de invitación a {Email}", to);
                return false;
            }
        }

        /// <summary>ES: Enlace a la app web con parámetros en la consulta (respeta un #fragmento si lo hay).</summary>
        private string WebLink(params (string Key, string Value)[] query)
        {
            // App:WebUrl (Render o appsettings) → Push:WebLink → URL actual de la app web. Se ignoran valores vacíos.
            var baseLink = new[] { configuration["App:WebUrl"], configuration["Push:WebLink"], DefaultWebUrl }
                .First(v => !string.IsNullOrWhiteSpace(v))!.Trim();
            var hash = baseLink.IndexOf('#');
            var fragment = hash >= 0 ? baseLink[hash..] : string.Empty;
            var path = hash >= 0 ? baseLink[..hash] : baseLink;
            var qs = string.Join('&', query.Select(p => $"{p.Key}={Uri.EscapeDataString(p.Value)}"));
            return $"{path}{(path.Contains('?') ? '&' : '?')}{qs}{fragment}";
        }

        private static TeamInvitationResultDto PendingResult(Guid id, string address, string? name, bool emailSent) => new()
        {
            Status = "pending-account",
            HasAccount = false,
            Email = address,
            AthleteName = name,
            InvitationId = id,
            EmailSent = emailSent,
        };

        internal static string? NormalizeEmail(string? value)
        {
            var s = (value ?? string.Empty).Trim().ToLowerInvariant();
            if (s.Length is < 5 or > 150) return null;
            try
            {
                return new MailAddress(s).Address == s ? s : null;
            }
            catch (FormatException)
            {
                return null;
            }
        }

        private static string? Clean(string? value, int max)
        {
            var s = value?.Trim();
            if (string.IsNullOrEmpty(s)) return null;
            return s.Length > max ? s[..max] : s;
        }

        /// <summary>ES: 32 bytes aleatorios en base64url (43 caracteres).</summary>
        private static string NewToken() =>
            Convert.ToBase64String(RandomNumberGenerator.GetBytes(32)).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    }
}
