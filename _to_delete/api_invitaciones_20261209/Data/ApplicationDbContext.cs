﻿using BocciaCoaching.Models.Entities;
using BocciaCoaching.Utils;
using Microsoft.EntityFrameworkCore;

namespace BocciaCoaching.Data
{
    public class ApplicationDbContext(DbContextOptions<ApplicationDbContext> options) : DbContext(options)
    {

        public DbSet<User> Users { get; set; }
        public DbSet<Rol> Roles { get; set; }
        public DbSet<UserRol> UserRoles { get; set; }
        public DbSet<Session> Sessions { get; set; }
        public DbSet<AthletesToEvaluated> AthletesToEvaluated { get; set; }
        public DbSet<EvaluationDetailStrength> EvaluationDetailStrengths { get; set; }
        public DbSet<Team> Teams { get; set; }
        public DbSet<TeamUser> TeamsUsers { get; set; }
        public DbSet<AssessStrength> AssessStrengths { get; set; }
        public DbSet<ModuleError> ModuleError { get; set; }
        public DbSet<LogError> LogError { get; set; }
        public DbSet<NotificationType> NotificationType { get; set; }
        public DbSet<NotificationMessage> NotificationMessage { get; set; }

        public DbSet<Event> Event { get; set; }
        public DbSet<LevelEvent> LevelEvent { get; set; }
        public DbSet<Achievement> Achievement { get; set; }
        public DbSet<StrengthStatistics> StrengthStatistics { get; set; }

        // Direction Assessment entities
        public DbSet<AssessDirection> AssessDirections { get; set; }
        public DbSet<EvaluationDetailDirection> EvaluationDetailDirections { get; set; }
        public DbSet<AthletesToEvaluatedDirection> AthletesToEvaluatedDirection { get; set; }
        public DbSet<DirectionStatistics> DirectionStatistics { get; set; }

        // Subscription entities
        public DbSet<SubscriptionType> SubscriptionTypes { get; set; }
        public DbSet<Subscription> Subscriptions { get; set; }
        public DbSet<Payment> Payments { get; set; }

        // SAREMAS+ Assessment entities
        public DbSet<SaremasEvaluation> SaremasEvaluations { get; set; }
        public DbSet<SaremasAthleteEvaluation> SaremasAthleteEvaluations { get; set; }
        public DbSet<SaremasThrow> SaremasThrows { get; set; }

        // Daily Wellness Assessment entities
        public DbSet<DailyWellness> DailyWellnessAssessments { get; set; }

        // Macrocycle entities
        public DbSet<Macrocycle> Macrocycles { get; set; }
        public DbSet<MacrocycleEvent> MacrocycleEvents { get; set; }
        public DbSet<MacrocyclePeriod> MacrocyclePeriods { get; set; }
        public DbSet<Mesocycle> Mesocycles { get; set; }
        public DbSet<Microcycle> Microcycles { get; set; }

        // Training Session entities
        public DbSet<TrainingSession> TrainingSessions { get; set; }
        public DbSet<SessionPart> SessionParts { get; set; }
        public DbSet<SessionSection> SessionSections { get; set; }

        // Microcycle Type entities
        public DbSet<MicrocycleType> MicrocycleTypes { get; set; }
        /// <summary>
        /// Configuración de días por tipo de microciclo.
        /// CoachId == null → default global. CoachId != null → override del coach.
        /// Unifica las antiguas tablas MicrocycleTypeDayDefault y CoachMicrocycleTypeDay.
        /// </summary>
        public DbSet<MicrocycleTypeDayDefault> MicrocycleTypeDayDefaults { get; set; }

        /// <summary>
        /// Distribución de componentes de entrenamiento personalizada por coach para cada tipo de microciclo.
        /// Permite que cada entrenador defina sus propios porcentajes por defecto (FísicaGeneral, Técnica, etc.)
        /// al generar nuevos macrociclos. Solo afecta al coach específico.
        /// </summary>
        public DbSet<CoachMicrocycleTypeDistribution> CoachMicrocycleTypeDistributions { get; set; }

        // Microcycle Day (días/porcentajes por instancia de microciclo)
        public DbSet<MicrocycleDay> MicrocycleDays { get; set; }

        // Autenticación: refresh tokens (solo se guarda el hash)
        public DbSet<RefreshToken> RefreshTokens { get; set; }

        // Back office: PQRS, tickets de soporte y consecutivos
        public DbSet<Pqrs> Pqrs { get; set; }
        public DbSet<PqrsEvent> PqrsEvents { get; set; }
        public DbSet<SupportTicket> SupportTickets { get; set; }
        public DbSet<TicketMessage> TicketMessages { get; set; }
        public DbSet<CaseSequence> CaseSequences { get; set; }

        // Firma del entrenador para los informes en PDF
        public DbSet<UserSignature> UserSignatures { get; set; }
        public DbSet<TicketAttachment> TicketAttachments { get; set; }
        public DbSet<CoachMesocycleDistribution> CoachMesocycleDistributions { get; set; }
        public DbSet<AthleteVpm> AthleteVpms { get; set; }
        public DbSet<AthleteThrowTimeTest> AthleteThrowTimeTests { get; set; }
        public DbSet<TeamMacrocycle> TeamMacrocycles { get; set; }
        public DbSet<PlanningTypeName> PlanningTypeNames { get; set; }
        public DbSet<TeamMacrocycleEvent> TeamMacrocycleEvents { get; set; }
        public DbSet<TeamMacrocycleLink> TeamMacrocycleLinks { get; set; }
        public DbSet<TeamTrainingSettings> TeamTrainingSettings { get; set; }
        public DbSet<RuleQuestion> RuleQuestions { get; set; }
        public DbSet<Quiz> Quizzes { get; set; }
        public DbSet<QuizItem> QuizItems { get; set; }
        public DbSet<QuizAttempt> QuizAttempts { get; set; }
        public DbSet<CoachActivity> CoachActivities { get; set; }
        public DbSet<SaremasTemplate> SaremasTemplates { get; set; }
        public DbSet<AthleteAchievement> AthleteAchievements { get; set; }
        public DbSet<UserPushToken> UserPushTokens { get; set; }
        public DbSet<CoachMicroTemplate> CoachMicroTemplates { get; set; }
        public DbSet<TechnicalNameOverride> TechnicalNameOverrides { get; set; }
        public DbSet<BocciaBall> BocciaBalls { get; set; }
        public DbSet<BocciaBallCalibration> BocciaBallCalibrations { get; set; }

        protected override void OnModelCreating(ModelBuilder modelBuilder)
        {
            // ---------- Back office ----------
            modelBuilder.Entity<Pqrs>(entity =>
            {
                entity.HasIndex(p => p.FilingNumber).IsUnique();
                entity.HasIndex(p => new { p.Status, p.DueDate });
                entity.HasIndex(p => p.RequesterId);
                entity.HasIndex(p => p.AssignedToId);
                entity.Property(p => p.Type).HasConversion<string>().HasMaxLength(20);
                entity.Property(p => p.Status).HasConversion<string>().HasMaxLength(20);
                entity.HasOne(p => p.Requester).WithMany().HasForeignKey(p => p.RequesterId).OnDelete(DeleteBehavior.Restrict);
                entity.HasOne(p => p.AssignedTo).WithMany().HasForeignKey(p => p.AssignedToId).OnDelete(DeleteBehavior.SetNull);
            });

            modelBuilder.Entity<PqrsEvent>(entity =>
            {
                entity.HasIndex(e => new { e.PqrsId, e.CreatedAt });
                entity.Property(e => e.Type).HasConversion<string>().HasMaxLength(20);
                entity.Property(e => e.FromStatus).HasConversion<string>().HasMaxLength(20);
                entity.Property(e => e.ToStatus).HasConversion<string>().HasMaxLength(20);
                entity.HasOne(e => e.Pqrs).WithMany(p => p.Events).HasForeignKey(e => e.PqrsId).OnDelete(DeleteBehavior.Cascade);
                entity.HasOne(e => e.Author).WithMany().HasForeignKey(e => e.AuthorId).OnDelete(DeleteBehavior.SetNull);
            });

            modelBuilder.Entity<SupportTicket>(entity =>
            {
                entity.HasIndex(t => t.TicketNumber).IsUnique();
                entity.HasIndex(t => new { t.Status, t.Priority });
                entity.HasIndex(t => t.RequesterId);
                entity.HasIndex(t => t.AssignedToId);
                entity.Property(t => t.Category).HasConversion<string>().HasMaxLength(20);
                entity.Property(t => t.Priority).HasConversion<string>().HasMaxLength(20);
                entity.Property(t => t.Status).HasConversion<string>().HasMaxLength(20);
                entity.HasOne(t => t.Requester).WithMany().HasForeignKey(t => t.RequesterId).OnDelete(DeleteBehavior.Restrict);
                entity.HasOne(t => t.AssignedTo).WithMany().HasForeignKey(t => t.AssignedToId).OnDelete(DeleteBehavior.SetNull);
            });

            modelBuilder.Entity<TicketMessage>(entity =>
            {
                entity.HasIndex(m => new { m.TicketId, m.CreatedAt });
                entity.HasOne(m => m.Ticket).WithMany(t => t.Messages).HasForeignKey(m => m.TicketId).OnDelete(DeleteBehavior.Cascade);
                entity.HasOne(m => m.Author).WithMany().HasForeignKey(m => m.AuthorId).OnDelete(DeleteBehavior.SetNull);
            });

            modelBuilder.Entity<CaseSequence>().HasKey(s => new { s.Prefix, s.Year });

            // RefreshToken → búsqueda por hash (única) y revocación masiva por usuario/sesión
            modelBuilder.Entity<RefreshToken>(entity =>
            {
                entity.HasIndex(t => t.TokenHash).IsUnique();
                entity.HasIndex(t => t.UserId);
                entity.HasIndex(t => t.FamilyId);
                entity.HasOne(t => t.User)
                    .WithMany()
                    .HasForeignKey(t => t.UserId)
                    .OnDelete(DeleteBehavior.Cascade);
            });

            base.OnModelCreating(modelBuilder);

            // Seed de roles con GUIDs fijos (antes eran 1=Admin, 2=Coach, 3=Atleta)
            modelBuilder.Entity<Rol>().HasData(
                new Rol { RolId = RoleIds.Admin, Description = "Admin" },
                new Rol { RolId = RoleIds.Coach, Description = "Coach" },
                new Rol { RolId = RoleIds.Athlete, Description = "Atleta" },
                new Rol { RolId = RoleIds.Support, Description = "Soporte" }
            );

            // Seed del módulo de error general (antes ModuleErrorId = 1)
            modelBuilder.Entity<ModuleError>().HasData(
                new ModuleError { ModuleErrorId = WellKnownIds.GeneralModule, Name = "General", Description = "Módulo general" }
            );

            // Seed de tipos de notificación (antes 1=General, 2=Invitación a equipo)
            modelBuilder.Entity<NotificationType>().HasData(
                new NotificationType { NotificationTypeId = WellKnownIds.NotificationTypeGeneral, Name = "General", Description = "Notificación general", Status = true, CreatedAt = new DateTime(2024, 1, 1) },
                new NotificationType { NotificationTypeId = WellKnownIds.NotificationTypeTeamInvitation, Name = "Invitación a equipo", Description = "Invitación para unirse a un equipo", Status = true, CreatedAt = new DateTime(2024, 1, 1) }
            );

            // MicrocycleTypeDayDefault → MicrocycleType
            modelBuilder.Entity<MicrocycleTypeDayDefault>()
                .HasOne(d => d.MicrocycleType)
                .WithMany(t => t.DayConfigs)
                .HasForeignKey(d => d.MicrocycleTypeId)
                .OnDelete(DeleteBehavior.Cascade);

            // MicrocycleTypeDayDefault → User (Coach, nullable)
            modelBuilder.Entity<MicrocycleTypeDayDefault>()
                .HasOne(d => d.Coach)
                .WithMany()
                .HasForeignKey(d => d.CoachId)
                .OnDelete(DeleteBehavior.SetNull)
                .IsRequired(false);

            // Microcycle → MicrocycleType (nullable, SetNull on delete del tipo)
            modelBuilder.Entity<Microcycle>()
                .HasOne(m => m.MicrocycleType)
                .WithMany()
                .HasForeignKey(m => m.MicrocycleTypeId)
                .OnDelete(DeleteBehavior.SetNull)
                .IsRequired(false);

            // MicrocycleDay → Microcycle (Cascade: al borrar el microciclo se borran sus días)
            modelBuilder.Entity<MicrocycleDay>()
                .HasOne(d => d.Microcycle)
                .WithMany(m => m.Days)
                .HasForeignKey(d => d.MicrocycleId)
                .OnDelete(DeleteBehavior.Cascade);

            // DailyWellness → un test por atleta por día
            modelBuilder.Entity<DailyWellness>()
                .HasIndex(w => new { w.AthleteId, w.AssessmentDate })
                .IsUnique();

            // DailyWellness → los registros existentes antes de McLean quedan como escala v1
            modelBuilder.Entity<DailyWellness>()
                .Property(w => w.ScaleVersion)
                .HasDefaultValue(DailyWellness.LegacyScaleVersion);

            // DailyWellness → User (Athlete)
            modelBuilder.Entity<DailyWellness>()
                .HasOne(w => w.Athlete)
                .WithMany()
                .HasForeignKey(w => w.AthleteId)
                .OnDelete(DeleteBehavior.Cascade);

            // DailyWellness → Team (nullable)
            modelBuilder.Entity<DailyWellness>()
                .HasOne(w => w.Team)
                .WithMany()
                .HasForeignKey(w => w.TeamId)
                .OnDelete(DeleteBehavior.SetNull)
                .IsRequired(false);
        }
    }
}
