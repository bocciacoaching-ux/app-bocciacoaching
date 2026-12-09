using System.Net;
using BocciaCoaching.Data;
using BocciaCoaching.Models.DTO.Email;
using BocciaCoaching.Models.Entities;
using BocciaCoaching.Services.Email;
using BocciaCoaching.Services.Interfaces;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using Microsoft.Extensions.Options;

namespace BocciaCoaching.Services.BackOffice
{
    /// <summary>ES: Configuración del back office (sección "BackOffice").</summary>
    public sealed class BackOfficeOptions
    {
        public const string SectionName = "BackOffice";

        /// <summary>Zona horaria para fechas locales (vencimientos de PQRS).</summary>
        public string TimeZone { get; set; } = "America/Bogota";

        /// <summary>Buzón del equipo de soporte que recibe aviso de cada PQRS y ticket nuevo (opcional).</summary>
        public string? SupportTeamEmail { get; set; }

        /// <summary>
        /// Plazo de respuesta en días hábiles por tipo de PQRS. Por defecto 15 (Ley 1755 de 2015, art. 14).
        /// </summary>
        public Dictionary<string, int> PqrsBusinessDays { get; set; } = new()
        {
            [nameof(PqrsType.Peticion)] = 15,
            [nameof(PqrsType.Queja)] = 15,
            [nameof(PqrsType.Reclamo)] = 15,
            [nameof(PqrsType.Sugerencia)] = 15
        };

        /// <summary>Tiempo objetivo de resolución de tickets, en horas, por prioridad.</summary>
        public Dictionary<string, int> TicketSlaHours { get; set; } = new()
        {
            [nameof(TicketPriority.Urgente)] = 4,
            [nameof(TicketPriority.Alta)] = 24,
            [nameof(TicketPriority.Media)] = 72,
            [nameof(TicketPriority.Baja)] = 120
        };

        public int BusinessDaysFor(PqrsType type)
            => PqrsBusinessDays.TryGetValue(type.ToString(), out var days) && days > 0 ? days : 15;

        public int SlaHoursFor(TicketPriority priority)
            => TicketSlaHours.TryGetValue(priority.ToString(), out var hours) && hours > 0 ? hours : 72;

        public TimeZoneInfo ResolveTimeZone()
            => TimeZoneInfo.TryFindSystemTimeZoneById(TimeZone, out var zone) ? zone : TimeZoneInfo.Utc;
    }

    /// <summary>ES: Consecutivos anuales sin huecos por concurrencia (PQRS-2026-000001, TCK-2026-000001).</summary>
    public interface ICaseSequenceRepository
    {
        Task<string> NextNumberAsync(string prefix, int year, CancellationToken cancellationToken = default);
    }

    public sealed class CaseSequenceRepository(ApplicationDbContext context) : ICaseSequenceRepository
    {
        public async Task<string> NextNumberAsync(string prefix, int year, CancellationToken cancellationToken = default)
        {
            // Incremento atómico en MySQL/MariaDB: LAST_INSERT_ID(expr) guarda el valor para esta conexión,
            // así dos radicaciones simultáneas nunca obtienen el mismo número.
            var connection = context.Database.GetDbConnection();
            var mustClose = connection.State != System.Data.ConnectionState.Open;
            if (mustClose)
                await connection.OpenAsync(cancellationToken);

            try
            {
                await using var command = connection.CreateCommand();
                command.Transaction = context.Database.CurrentTransaction?.GetDbTransaction();
                command.CommandText =
                    "INSERT INTO `CaseSequence` (`Prefix`, `Year`, `LastValue`) VALUES (@prefix, @year, LAST_INSERT_ID(1)) " +
                    "ON DUPLICATE KEY UPDATE `LastValue` = LAST_INSERT_ID(`LastValue` + 1); SELECT LAST_INSERT_ID();";

                var prefixParam = command.CreateParameter();
                prefixParam.ParameterName = "@prefix";
                prefixParam.Value = prefix;
                command.Parameters.Add(prefixParam);

                var yearParam = command.CreateParameter();
                yearParam.ParameterName = "@year";
                yearParam.Value = year;
                command.Parameters.Add(yearParam);

                var value = Convert.ToInt64(await command.ExecuteScalarAsync(cancellationToken));
                return $"{prefix}-{year}-{value:D6}";
            }
            finally
            {
                if (mustClose)
                    await connection.CloseAsync();
            }
        }
    }

    /// <summary>
    /// ES: Correos del back office. Un fallo de envío nunca rompe la operación: se registra en el log.
    /// Todo el contenido escrito por usuarios se codifica en HTML para evitar inyecciones en el correo.
    /// </summary>
    public sealed class BackOfficeNotifier(
        IEmailService emailService,
        IOptions<BackOfficeOptions> options,
        ILogger<BackOfficeNotifier> logger)
    {
        private readonly BackOfficeOptions _options = options.Value;

        public Task PqrsFiledAsync(Pqrs pqrs, string? email, string? name) => SendAsync(email, name,
            $"Radicamos tu {Label(pqrs.Type)} {pqrs.FilingNumber}",
            $"Hola {E(name)},",
            $"Recibimos tu {Label(pqrs.Type).ToLowerInvariant()} <b>\"{E(pqrs.Subject)}\"</b> con el radicado <b>{pqrs.FilingNumber}</b>.",
            $"Te responderemos a más tardar el <b>{pqrs.DueDate:dd/MM/yyyy}</b>. Puedes consultar el estado en la app.");

        public Task PqrsTeamAlertAsync(Pqrs pqrs) => SendAsync(_options.SupportTeamEmail, "Equipo de soporte",
            $"Nueva {Label(pqrs.Type)} {pqrs.FilingNumber}",
            "Hola equipo,",
            $"Se radicó la {Label(pqrs.Type).ToLowerInvariant()} <b>{pqrs.FilingNumber}</b>: \"{E(pqrs.Subject)}\".",
            $"Vence el <b>{pqrs.DueDate:dd/MM/yyyy}</b>.");

        public Task PqrsRespondedAsync(Pqrs pqrs, string? email, string? name) => SendAsync(email, name,
            $"Respuesta a tu radicado {pqrs.FilingNumber}",
            $"Hola {E(name)},",
            $"Respondimos tu {Label(pqrs.Type).ToLowerInvariant()} <b>{pqrs.FilingNumber}</b> (\"{E(pqrs.Subject)}\"):",
            EmailTemplate.Box(E(pqrs.Response)),
            "Si la respuesta no resuelve tu solicitud, puedes reabrirla desde la app.");

        public Task PqrsStatusChangedAsync(Pqrs pqrs, string? email, string? name) => SendAsync(email, name,
            $"Tu radicado {pqrs.FilingNumber} cambió de estado",
            $"Hola {E(name)},",
            $"Tu {Label(pqrs.Type).ToLowerInvariant()} <b>{pqrs.FilingNumber}</b> ahora está: <b>{StatusLabel(pqrs.Status)}</b>.");

        public Task TicketCreatedAsync(SupportTicket ticket, string? email, string? name) => SendAsync(email, name,
            $"Ticket {ticket.TicketNumber} creado",
            $"Hola {E(name)},",
            $"Creamos tu ticket <b>{ticket.TicketNumber}</b>: \"{E(ticket.Subject)}\" (prioridad {ticket.Priority}).",
            "Te avisaremos por este medio cuando el equipo de soporte responda.");

        public Task TicketTeamAlertAsync(SupportTicket ticket) => SendAsync(_options.SupportTeamEmail, "Equipo de soporte",
            $"Nuevo ticket {ticket.TicketNumber} ({ticket.Priority})",
            "Hola equipo,",
            $"Nuevo ticket <b>{ticket.TicketNumber}</b> [{ticket.Category}] prioridad <b>{ticket.Priority}</b>: \"{E(ticket.Subject)}\".");

        public Task TicketRepliedAsync(SupportTicket ticket, string message, string? email, string? name) => SendAsync(email, name,
            $"Respuesta en tu ticket {ticket.TicketNumber}",
            $"Hola {E(name)},",
            $"El equipo de soporte respondió tu ticket <b>{ticket.TicketNumber}</b>:",
            EmailTemplate.Box(E(message)));

        public Task TicketStatusChangedAsync(SupportTicket ticket, string? email, string? name) => SendAsync(email, name,
            $"Tu ticket {ticket.TicketNumber} cambió de estado",
            $"Hola {E(name)},",
            $"Tu ticket <b>{ticket.TicketNumber}</b> ahora está: <b>{TicketStatusLabel(ticket.Status)}</b>.");

        public Task AccountDisabledAsync(string? email, string? name) => SendAsync(email, name,
            "Tu cuenta fue desactivada",
            $"Hola {E(name)},",
            "Un administrador desactivó tu cuenta. Si crees que es un error, contáctanos.");

        public Task PasswordResetByAdminAsync(string? email, string? name) => SendAsync(email, name,
            "Tu contraseña fue restablecida",
            $"Hola {E(name)},",
            "Un administrador restableció tu contraseña. Te entregará una contraseña temporal que deberás cambiar al iniciar sesión.",
            "Si no reconoces esta acción, contáctanos.");

        public Task PlanAssignedAsync(string? email, string? name, string planName, DateTime? endDate) => SendAsync(email, name,
            $"Tu plan ahora es {planName}",
            $"Hola {E(name)},",
            $"Un administrador te asignó el plan <b>{E(planName)}</b>" +
            (endDate is { } end ? $", vigente hasta el <b>{end:dd/MM/yyyy}</b> (UTC)." : "."),
            "Las funcionalidades de tu nuevo plan ya están disponibles en la app.");

        public Task PlanRemovedAsync(string? email, string? name, string? defaultPlanName) => SendAsync(email, name,
            "Tu plan cambió",
            $"Hola {E(name)},",
            defaultPlanName is null
                ? "Un administrador retiró tu plan de suscripción."
                : $"Un administrador retiró tu plan de suscripción. Ahora tienes el plan <b>{E(defaultPlanName)}</b>.");

        // ---------------- helpers ----------------

        private async Task SendAsync(string? email, string? name, string subject, params string[] paragraphs)
        {
            if (string.IsNullOrWhiteSpace(email))
                return;

            // Plantilla de marca: los bloques ya armados (recuadros) van tal cual; el resto, como párrafos.
            var html = EmailTemplate.Render(subject,
                paragraphs.Select(p => p.TrimStart().StartsWith("<table", StringComparison.Ordinal) ? p : EmailTemplate.Paragraph(p)));

            try
            {
                var sent = await emailService.SendEmailNotificationAsync(new EmailNotificationDto
                {
                    ToEmail = email,
                    ToName = name ?? string.Empty,
                    Subject = subject,
                    HtmlBody = html,
                    PlainTextBody = EmailTemplate.ToPlainText(html),
                    IsHtml = true
                });
                if (!sent)
                    logger.LogWarning("No se pudo enviar el correo '{Subject}' a {Email}", subject, email);
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Error enviando el correo '{Subject}' a {Email}", subject, email);
            }
        }

        private static string E(string? text) => WebUtility.HtmlEncode(text ?? string.Empty);

        public static string Label(PqrsType type) => type switch
        {
            PqrsType.Peticion => "Petición",
            PqrsType.Queja => "Queja",
            PqrsType.Reclamo => "Reclamo",
            _ => "Sugerencia"
        };

        public static string StatusLabel(PqrsStatus status) => status switch
        {
            PqrsStatus.Radicada => "Radicada",
            PqrsStatus.EnTramite => "En trámite",
            PqrsStatus.Respondida => "Respondida",
            _ => "Cerrada"
        };

        public static string TicketStatusLabel(TicketStatus status) => status switch
        {
            TicketStatus.Abierto => "Abierto",
            TicketStatus.EnProgreso => "En progreso",
            TicketStatus.EsperandoUsuario => "Esperando tu respuesta",
            TicketStatus.Resuelto => "Resuelto",
            _ => "Cerrado"
        };
    }
}
