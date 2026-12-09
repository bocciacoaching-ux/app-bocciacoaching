using BocciaCoaching.Models.DTO.Auth;
using BocciaCoaching.Models.DTO.Email;
using static BocciaCoaching.Services.Email.EmailTemplate;

namespace BocciaCoaching.Services.Email
{
    /// <summary>ES: Correo listo para enviar (asunto, HTML de marca y texto plano).</summary>
    public sealed record EmailContent(string Subject, string Html, string Text);

    /// <summary>
    /// ES: Correos de la app con la plantilla de marca. Los usan tanto el envío por SMTP
    /// (<c>EmailService</c>) como por la API de Hostinger (<c>HostingerMailService</c>).
    /// </summary>
    public static class EmailTemplates
    {
        public static EmailContent SecurityCode(EmailParametersDto dto)
        {
            var minutes = dto.MinutesValid > 0 ? dto.MinutesValid : 5;
            const string subject = "Tu código de verificación";
            var html = Render(subject,
            [
                Paragraph("Hola,"),
                Paragraph("Usa este código para continuar en Boccia Coaching:"),
                Code(dto.Code),
                Paragraph($"El código vence en <b>{minutes} minutos</b>."),
                Note("Si no solicitaste este código, ignora este correo: tu cuenta sigue segura."),
            ], preheader: $"Tu código es {dto.Code}");
            return new EmailContent(subject, html, ToPlainText(html));
        }

        public static EmailContent TeamInvitation(TeamInvitationEmailDto dto)
        {
            var subject = $"Invitación al equipo {dto.TeamName}";
            var html = Render("¡Te invitaron a un equipo!",
            [
                Paragraph($"Hola <b>{E(dto.AthleteName)}</b>,"),
                Paragraph($"El entrenador <b>{E(dto.CoachName)}</b> te invitó a unirte al equipo <b>{E(dto.TeamName)}</b> en Boccia Coaching."),
                Paragraph("Acepta la invitación para ver tus sesiones, evaluaciones y estadísticas."),
            ], new Button("Aceptar invitación", dto.InvitationLink), preheader: subject);
            return new EmailContent(subject, html, ToPlainText(html));
        }

        public static EmailContent GeneralNotification(GeneralNotificationEmailDto dto)
        {
            var html = Render(dto.NotificationTitle,
            [
                Paragraph($"Hola <b>{E(dto.RecipientName)}</b>,"),
                Box((string.IsNullOrWhiteSpace(dto.NotificationType) ? string.Empty : $"<b>{E(dto.NotificationType)}</b><br>") + E(dto.NotificationMessage)),
                Paragraph("Puedes ver más detalles en la app Boccia Coaching."),
            ]);
            return new EmailContent(dto.NotificationTitle, html, ToPlainText(html));
        }
    }
}
