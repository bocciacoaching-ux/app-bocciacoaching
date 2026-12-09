using BocciaCoaching.Data;
using BocciaCoaching.Models.Entities;
using BocciaCoaching.Utils;
using Microsoft.EntityFrameworkCore;

namespace BocciaCoaching.Services.Maintenance
{
    public sealed class StatisticsMaintenanceResult
    {
        public bool AthletesTableCreated { get; set; }
        public int AthletesBackfilled { get; set; }
        public int StrengthUpdated { get; set; }
        public int StrengthCreated { get; set; }
        public int DirectionUpdated { get; set; }
        public int DirectionCreated { get; set; }
        public int DirectionDeviationsFilled { get; set; }
    }

    public interface IStatisticsMaintenanceService
    {
        Task<StatisticsMaintenanceResult> RunAsync(CancellationToken ct = default);
    }

    /// <summary>
    /// ES: Pone al día la base de datos de las pruebas de fuerza y dirección. Es idempotente
    /// (se puede ejecutar cuantas veces se quiera):
    /// <list type="number">
    /// <item>Crea las tablas <c>AthletesToEvaluated</c>, <c>UserSignature</c> y <c>TicketAttachment</c> si no existen.</item>
    /// <item>Registra en <c>AthletesToEvaluated</c> a los atletas que ya tienen lanzamientos de fuerza.</item>
    /// <item>Marca la desviación (izquierda/derecha) de los lanzamientos de dirección que no la
    /// tienen, a partir de la coordenada X (vista del atleta; la zona del jack es centro).</item>
    /// <item>Recalcula todas las estadísticas guardadas a partir de los lanzamientos, en escala
    /// 0-100 (antes se guardaban como fracción 0-1).</item>
    /// <item>Crea las estadísticas que faltan para los atletas que completaron los 36 lanzamientos.</item>
    /// </list>
    /// </summary>
    public sealed class StatisticsMaintenanceService(
        ApplicationDbContext context,
        ILogger<StatisticsMaintenanceService> logger) : IStatisticsMaintenanceService
    {
        private static readonly string[] CancelledStates = ["C", "Cancelled"];

        public async Task<StatisticsMaintenanceResult> RunAsync(CancellationToken ct = default)
        {
            var result = new StatisticsMaintenanceResult();

            result.AthletesTableCreated = await EnsureTablesAsync(ct);
            result.AthletesBackfilled = await BackfillAthletesAsync(ct);
            result.DirectionDeviationsFilled = await FillDirectionDeviationsAsync(ct);
            await RecalculateStrengthAsync(result, ct);
            await RecalculateDirectionAsync(result, ct);
            await BackfillGeoAsync(ct);

            logger.LogInformation(
                "Mantenimiento de estadísticas: tabla AthletesToEvaluated creada={Created}, atletas registrados={Athletes}, " +
                "desviaciones completadas={Dev}, fuerza actualizadas={SU} creadas={SC}, dirección actualizadas={DU} creadas={DC}",
                result.AthletesTableCreated, result.AthletesBackfilled, result.DirectionDeviationsFilled,
                result.StrengthUpdated, result.StrengthCreated, result.DirectionUpdated, result.DirectionCreated);
            return result;
        }

        // ── Tablas ────────────────────────────────────────────────────────

        private async Task<bool> TableExistsAsync(string table, CancellationToken ct)
        {
            var count = await context.Database
                .SqlQueryRaw<int>("SELECT COUNT(*) AS `Value` FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = {0}", table)
                .SingleAsync(ct);
            return count > 0;
        }

        private async Task<bool> EnsureTablesAsync(CancellationToken ct)
        {
            var created = false;
            if (!await TableExistsAsync("AthletesToEvaluated", ct))
            {
                await context.Database.ExecuteSqlRawAsync("""
                    CREATE TABLE IF NOT EXISTS `AthletesToEvaluated` (
                        `AthletesToEvaluatedId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                        `CoachId`               char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                        `AthleteId`             char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                        `AssessStrengthId`      char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                        PRIMARY KEY (`AthletesToEvaluatedId`),
                        INDEX `IX_AthletesToEvaluated_AssessStrengthId` (`AssessStrengthId`),
                        INDEX `IX_AthletesToEvaluated_AthleteId` (`AthleteId`),
                        INDEX `IX_AthletesToEvaluated_CoachId` (`CoachId`)
                    ) CHARACTER SET = utf8mb4;
                    """, ct);
                created = true;
                logger.LogWarning("Se creó la tabla AthletesToEvaluated, que no existía en la base de datos.");
            }

            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `UserSignature` (
                    `UserId`      char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `ContentType` varchar(20) NOT NULL,
                    `ImageBase64` longtext NOT NULL,
                    `UpdatedAt`   datetime(6) NOT NULL,
                    PRIMARY KEY (`UserId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);

            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `TicketAttachment` (
                    `AttachmentId`    char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TicketId`        char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TicketMessageId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `FileName`        varchar(200) NOT NULL,
                    `ContentType`     varchar(50) NOT NULL,
                    `SizeBytes`       bigint NOT NULL,
                    `DataBase64`      longtext NOT NULL,
                    `UploadedById`    char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `CreatedAt`       datetime(6) NOT NULL,
                    PRIMARY KEY (`AttachmentId`),
                    INDEX `IX_TicketAttachment_TicketId` (`TicketId`),
                    INDEX `IX_TicketAttachment_TicketMessageId` (`TicketMessageId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);

            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `CoachMesocycleDistribution` (
                    `CoachMesocycleDistributionId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`        char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `MesocycleType`  varchar(30) NOT NULL,
                    `FisicaGeneral`  double NOT NULL,
                    `FisicaEspecial` double NOT NULL,
                    `Tecnica`        double NOT NULL,
                    `Tactica`        double NOT NULL,
                    `Teorica`        double NOT NULL,
                    `Psicologica`    double NOT NULL,
                    `UpdatedAt`      datetime(6) NOT NULL,
                    PRIMARY KEY (`CoachMesocycleDistributionId`),
                    UNIQUE INDEX `IX_CoachMesocycleDistribution_Coach_Type` (`CoachId`, `MesocycleType`)
                ) CHARACTER SET = utf8mb4;
                """, ct);

            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `AthleteVpm` (
                    `AthleteId`   char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `BaseVpm`     int NOT NULL,
                    `UpdatedById` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `UpdatedAt`   datetime(6) NOT NULL,
                    PRIMARY KEY (`AthleteId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);

            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `CoachMicroTemplate` (
                    `CoachMicroTemplateId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`   char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TypeKey`   varchar(30) NOT NULL,
                    `Json`      longtext NOT NULL,
                    `UpdatedAt` datetime(6) NOT NULL,
                    PRIMARY KEY (`CoachMicroTemplateId`),
                    UNIQUE INDEX `IX_CoachMicroTemplate_Coach_Type` (`CoachId`, `TypeKey`)
                ) CHARACTER SET = utf8mb4;
                """, ct);

            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `TechnicalNameOverride` (
                    `TechnicalNameOverrideId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `ComponentKey` varchar(30) NOT NULL,
                    `Code`         varchar(20) NOT NULL,
                    `Name`         varchar(80) NOT NULL,
                    `UpdatedById`  char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `UpdatedAt`    datetime(6) NOT NULL,
                    PRIMARY KEY (`TechnicalNameOverrideId`),
                    UNIQUE INDEX `IX_TechnicalNameOverride_Key_Code` (`ComponentKey`, `Code`)
                ) CHARACTER SET = utf8mb4;
                """, ct);

            // Montaje del ejercicio en la cancha (modalidad, cajón, color, distancia, mano).
            await EnsureColumnAsync("SessionSection", "Modality", "varchar(15) NULL", ct);
            await EnsureColumnAsync("SessionSection", "Box", "int NULL", ct);
            await EnsureColumnAsync("SessionSection", "BallColor", "varchar(10) NULL", ct);
            await EnsureColumnAsync("SessionSection", "Distance", "varchar(10) NULL", ct);
            await EnsureColumnAsync("SessionSection", "RightHandPercent", "int NULL", ct);

            // Prueba de tiempo de 10 bolas y sesión de referencia del atleta (VPM).
            await EnsureColumnAsync("AthleteVpm", "SecondsPerBall", "double NULL", ct);
            await EnsureColumnAsync("AthleteVpm", "SessionMinutes", "int NULL", ct);
            await EnsureColumnAsync("AthleteVpm", "PhysicalMinutes", "int NULL", ct);
            await EnsureColumnAsync("AthleteVpm", "TheoryMinutes", "int NULL", ct);
            await EnsureColumnAsync("AthleteVpm", "PsychologyMinutes", "int NULL", ct);
            await EnsureColumnAsync("AthleteVpm", "VpmSource", "varchar(10) NULL", ct);
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `AthleteThrowTimeTest` (
                    `AthleteThrowTimeTestId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `AthleteId`      char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`        char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `TestDate`       datetime(6) NOT NULL,
                    `ThrowsJson`     text NOT NULL,
                    `SetupAverage`   double NOT NULL,
                    `GestureAverage` double NOT NULL,
                    `CollectAverage` double NOT NULL,
                    `SecondsPerBall` double NOT NULL,
                    `Notes`          varchar(500) NULL,
                    PRIMARY KEY (`AthleteThrowTimeTestId`),
                    INDEX `IX_AthleteThrowTimeTest_Athlete` (`AthleteId`, `TestDate`)
                ) CHARACTER SET = utf8mb4;
                """, ct);

            // Nombres de microciclos base y mesociclos definidos en el back office.
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `PlanningTypeName` (
                    `PlanningTypeNameId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Kind`        varchar(10) NOT NULL,
                    `TypeKey`     varchar(30) NOT NULL,
                    `Name`        varchar(60) NOT NULL,
                    `Description` varchar(300) NULL,
                    `UpdatedById` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `UpdatedAt`   datetime(6) NOT NULL,
                    PRIMARY KEY (`PlanningTypeNameId`),
                    UNIQUE INDEX `IX_PlanningTypeName_Kind_Key` (`Kind`, `TypeKey`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            BocciaCoaching.Services.Planning.PlanningNames.Load(await context.PlanningTypeNames.AsNoTracking()
                .Select(r => new BocciaCoaching.Services.Planning.PlanningNames.PlanningTypeNameRow(r.Kind, r.TypeKey, r.Name, r.Description))
                .ToListAsync(ct));

            // Macrociclo general del equipo (calendario con los atletas de cada evento).
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `TeamMacrocycle` (
                    `TeamMacrocycleId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TeamId`        char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`       char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Name`          varchar(150) NOT NULL,
                    `StartDate`     datetime(6) NOT NULL,
                    `EndDate`       datetime(6) NOT NULL,
                    `Notes`         varchar(1000) NULL,
                    `PlanningModel` varchar(20) NULL,
                    `AthleteIdsJson` text NOT NULL,
                    `CreatedAt`     datetime(6) NOT NULL,
                    `UpdatedAt`     datetime(6) NULL,
                    `GeneratedAt`   datetime(6) NULL,
                    PRIMARY KEY (`TeamMacrocycleId`),
                    INDEX `IX_TeamMacrocycle_Team` (`TeamId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `TeamMacrocycleEvent` (
                    `TeamMacrocycleEventId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TeamMacrocycleId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Name`      varchar(150) NOT NULL,
                    `Type`      varchar(30) NOT NULL,
                    `Level`     varchar(20) NULL,
                    `StartDate` datetime(6) NOT NULL,
                    `EndDate`   datetime(6) NOT NULL,
                    `Location`  varchar(200) NULL,
                    `Notes`     varchar(1000) NULL,
                    `AthleteIdsJson` text NOT NULL,
                    PRIMARY KEY (`TeamMacrocycleEventId`),
                    INDEX `IX_TeamMacrocycleEvent_Team` (`TeamMacrocycleId`),
                    CONSTRAINT `FK_TeamMacrocycleEvent_TeamMacrocycle` FOREIGN KEY (`TeamMacrocycleId`)
                        REFERENCES `TeamMacrocycle` (`TeamMacrocycleId`) ON DELETE CASCADE
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `TeamMacrocycleLink` (
                    `TeamMacrocycleLinkId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TeamMacrocycleId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `AthleteId`     char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `MacrocycleId`  char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `SyncedAt`      datetime(6) NOT NULL,
                    PRIMARY KEY (`TeamMacrocycleLinkId`),
                    UNIQUE INDEX `IX_TeamMacrocycleLink_Athlete` (`TeamMacrocycleId`, `AthleteId`),
                    CONSTRAINT `FK_TeamMacrocycleLink_TeamMacrocycle` FOREIGN KEY (`TeamMacrocycleId`)
                        REFERENCES `TeamMacrocycle` (`TeamMacrocycleId`) ON DELETE CASCADE
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await EnsureColumnAsync("MacrocycleEvent", "TeamEventId",
                "char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL", ct);

            // Evaluaciones con una mano o con ambas (simultánea).
            foreach (var table in new[] { "AssessStrength", "AssessDirection", "SaremasEvaluation" })
            {
                await EnsureColumnAsync(table, "HandMode", "varchar(10) NULL", ct);
                await EnsureColumnAsync(table, "Hand", "varchar(10) NULL", ct);
            }
            foreach (var table in new[] { "EvaluationDetailStrength", "EvaluationDetailDirection", "SaremasThrow" })
                await EnsureColumnAsync(table, "Hand", "varchar(10) NULL", ct);

            // Sesión de entrenamiento: reglas del equipo (ubicación, fotos, ritmo), aciertos por tanda,
            // ubicación al iniciar y retroalimentación del atleta.
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `TeamTrainingSettings` (
                    `TeamId`            char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `RequireLocation`   tinyint(1) NOT NULL DEFAULT 0,
                    `VenueName`         varchar(150) NULL,
                    `VenueLatitude`     double NULL,
                    `VenueLongitude`    double NULL,
                    `VenueRadiusMeters` int NOT NULL DEFAULT 150,
                    `RequirePhotos`     tinyint(1) NOT NULL DEFAULT 0,
                    `MinPhotos`         int NOT NULL DEFAULT 1,
                    `EnforcePace`       tinyint(1) NOT NULL DEFAULT 1,
                    `UpdatedById`       char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `UpdatedAt`         datetime(6) NOT NULL,
                    PRIMARY KEY (`TeamId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await EnsureColumnAsync("SessionSection", "Hits", "int NULL", ct);
            await EnsureColumnAsync("SessionSection", "Meters", "double NULL", ct);

            // Notificaciones: título, categoría, fechas de creación / lectura / borrado y tipos nuevos.
            await EnsureColumnAsync("NotificationMessage", "Title", "varchar(150) NULL", ct);
            await EnsureColumnAsync("NotificationMessage", "Kind", "varchar(30) NULL", ct);
            await EnsureColumnAsync("NotificationMessage", "CreatedAt", "datetime(6) NULL", ct);
            await EnsureColumnAsync("NotificationMessage", "ReadAt", "datetime(6) NULL", ct);
            await EnsureColumnAsync("NotificationMessage", "HiddenAt", "datetime(6) NULL", ct);
            await EnsureColumnAsync("NotificationMessage", "Target", "varchar(200) NULL", ct);
            await context.Database.ExecuteSqlRawAsync("""
                INSERT IGNORE INTO `NotificationType` (`NotificationTypeId`, `Name`, `Description`, `Status`, `CreatedAt`) VALUES
                ('00000000-0000-0000-0000-0000000000B3', 'Entrenamiento', 'Sesiones programadas, canceladas o pendientes', 1, '2026-12-04'),
                ('00000000-0000-0000-0000-0000000000B4', 'Evaluación', 'Evaluaciones asignadas o terminadas', 1, '2026-12-04'),
                ('00000000-0000-0000-0000-0000000000B5', 'Retroalimentación', 'El atleta terminó su sesión y dejó su retroalimentación', 1, '2026-12-04'),
                ('00000000-0000-0000-0000-0000000000B6', 'Planificación', 'Macrociclos y microciclos asignados o actualizados', 1, '2026-12-04'),
                ('00000000-0000-0000-0000-0000000000B7', 'Equipo', 'Respuestas a invitaciones y cambios del equipo', 1, '2026-12-04');
                """, ct);
            // Las invitaciones ya respondidas (Status = 0) quedan como leídas.
            await context.Database.ExecuteSqlRawAsync(
                "UPDATE `NotificationMessage` SET `ReadAt` = UTC_TIMESTAMP(6) WHERE `ReadAt` IS NULL AND `Status` = 0", ct);
            await EnsureIndexAsync("NotificationMessage", "IX_NotificationMessage_Receiver_Inbox",
                "(`ReceiverId`, `HiddenAt`, `ReadAt`, `CreatedAt`)", ct);
            // Entrenamiento teórico: preguntas propias, cuestionarios, preguntas del cuestionario,
            // intentos del atleta y bloque teórico en la sesión.
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `RuleQuestion` (
                    `RuleQuestionId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `OwnerId`     char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Type`        varchar(20) NOT NULL,
                    `Topic`       varchar(80) NOT NULL,
                    `Difficulty`  int NOT NULL DEFAULT 1,
                    `RuleRef`     varchar(40) NULL,
                    `Text`        text NOT NULL,
                    `OptionsJson` text NOT NULL,
                    `Explanation` text NULL,
                    `CreatedAt`   datetime(6) NOT NULL,
                    `UpdatedAt`   datetime(6) NULL,
                    PRIMARY KEY (`RuleQuestionId`),
                    INDEX `IX_RuleQuestion_Owner` (`OwnerId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `Quiz` (
                    `QuizId`           char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`          char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TeamId`           char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `Title`            varchar(150) NOT NULL,
                    `Description`      varchar(1000) NULL,
                    `PassPercent`      int NOT NULL DEFAULT 70,
                    `ShuffleQuestions` tinyint(1) NOT NULL DEFAULT 0,
                    `ShuffleOptions`   tinyint(1) NOT NULL DEFAULT 0,
                    `IsArchived`       tinyint(1) NOT NULL DEFAULT 0,
                    `CreatedAt`        datetime(6) NOT NULL,
                    `UpdatedAt`        datetime(6) NULL,
                    PRIMARY KEY (`QuizId`),
                    INDEX `IX_Quiz_Coach` (`CoachId`, `IsArchived`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `QuizItem` (
                    `QuizItemId`  char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `QuizId`      char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Order`       int NOT NULL,
                    `Points`      double NOT NULL DEFAULT 1,
                    `SourceId`    varchar(60) NULL,
                    `Type`        varchar(20) NOT NULL,
                    `Topic`       varchar(80) NULL,
                    `RuleRef`     varchar(40) NULL,
                    `Text`        text NOT NULL,
                    `OptionsJson` text NOT NULL,
                    `Explanation` text NULL,
                    PRIMARY KEY (`QuizItemId`),
                    INDEX `IX_QuizItem_Quiz` (`QuizId`, `Order`),
                    CONSTRAINT `FK_QuizItem_Quiz` FOREIGN KEY (`QuizId`) REFERENCES `Quiz` (`QuizId`) ON DELETE CASCADE
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `QuizAttempt` (
                    `QuizAttemptId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `QuizId`        char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `AthleteId`     char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `SessionPartId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `StartedAt`     datetime(6) NOT NULL,
                    `SubmittedAt`   datetime(6) NULL,
                    `Score`         double NOT NULL DEFAULT 0,
                    `MaxScore`      double NOT NULL DEFAULT 0,
                    `Percent`       double NOT NULL DEFAULT 0,
                    `Status`        varchar(20) NOT NULL,
                    `AnswersJson`   text NOT NULL,
                    `GradedById`    char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `GradedAt`      datetime(6) NULL,
                    PRIMARY KEY (`QuizAttemptId`),
                    INDEX `IX_QuizAttempt_Quiz` (`QuizId`, `SubmittedAt`),
                    INDEX `IX_QuizAttempt_Athlete_Part` (`AthleteId`, `SessionPartId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await EnsureColumnAsync("SessionPart", "QuizId", "char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL", ct);

            // Agenda del entrenador: actividades propias.
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `CoachActivity` (
                    `CoachActivityId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`   char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TeamId`    char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `Title`     varchar(150) NOT NULL,
                    `Type`      varchar(30) NOT NULL,
                    `StartAt`   datetime(6) NOT NULL,
                    `EndAt`     datetime(6) NOT NULL,
                    `AllDay`    tinyint(1) NOT NULL DEFAULT 0,
                    `Location`  varchar(200) NULL,
                    `Notes`     varchar(2000) NULL,
                    `CreatedAt` datetime(6) NOT NULL,
                    `UpdatedAt` datetime(6) NULL,
                    PRIMARY KEY (`CoachActivityId`),
                    INDEX `IX_CoachActivity_Coach_Start` (`CoachId`, `StartAt`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            // SAREMAS+: pruebas diseñadas por el entrenador.
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `SaremasTemplate` (
                    `SaremasTemplateId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`     char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Name`        varchar(120) NOT NULL,
                    `Description` varchar(500) NULL,
                    `PlanJson`    text NOT NULL,
                    `IsArchived`  tinyint(1) NOT NULL DEFAULT 0,
                    `CreatedAt`   datetime(6) NOT NULL,
                    `UpdatedAt`   datetime(6) NULL,
                    PRIMARY KEY (`SaremasTemplateId`),
                    INDEX `IX_SaremasTemplate_Coach` (`CoachId`, `IsArchived`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            // Logros del atleta (medallas y torneos).
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `AthleteAchievement` (
                    `AthleteAchievementId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `AthleteId`  char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Tournament` varchar(200) NOT NULL,
                    `EventDate`  datetime(6) NOT NULL,
                    `Level`      varchar(20) NOT NULL,
                    `Location`   varchar(150) NULL,
                    `Category`   varchar(20) NULL,
                    `Modality`   varchar(20) NULL,
                    `Medal`      varchar(20) NOT NULL,
                    `Position`   int NULL,
                    `CoachId`    char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `CoachName`  varchar(150) NULL,
                    `Notes`      varchar(1000) NULL,
                    `CreatedAt`  datetime(6) NOT NULL,
                    `UpdatedAt`  datetime(6) NULL,
                    PRIMARY KEY (`AthleteAchievementId`),
                    INDEX `IX_AthleteAchievement_Athlete_Date` (`AthleteId`, `EventDate`),
                    INDEX `IX_AthleteAchievement_Coach` (`CoachId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            // Equipo o club con el que el atleta ganó el logro.
            await EnsureColumnAsync("AthleteAchievement", "TeamId", "char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL", ct);
            await EnsureColumnAsync("AthleteAchievement", "TeamName", "varchar(150) NULL", ct);
            // Logros registrados antes de este cambio: se toma el equipo del
            // entrenador marcado (si el atleta sigue en él). Solo los anteriores,
            // para no cambiar los que el atleta deje sin equipo a propósito.
            await context.Database.ExecuteSqlRawAsync("""
                UPDATE `AthleteAchievement` a
                JOIN `Team` t ON t.`CoachId` = a.`CoachId`
                JOIN `TeamUser` tu ON tu.`TeamId` = t.`TeamId` AND tu.`UserId` = a.`AthleteId`
                SET a.`TeamId` = t.`TeamId`, a.`TeamName` = LEFT(t.`NameTeam`, 150)
                WHERE a.`TeamId` IS NULL AND a.`TeamName` IS NULL AND a.`CoachId` IS NOT NULL
                  AND a.`CreatedAt` < '2026-12-08';
                """, ct);
            await EnsureColumnAsync("SaremasEvaluation", "TemplateId", "char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL", ct);
            await EnsureColumnAsync("SaremasEvaluation", "TemplateName", "varchar(120) NULL", ct);
            await EnsureColumnAsync("SaremasEvaluation", "PlanJson", "text NULL", ct);
            await EnsureColumnAsync("TrainingSession", "StartLatitude", "double NULL", ct);
            await EnsureColumnAsync("TrainingSession", "StartLongitude", "double NULL", ct);
            await EnsureColumnAsync("TrainingSession", "StartDistanceMeters", "double NULL", ct);
            await EnsureColumnAsync("TrainingSession", "AthleteRpe", "int NULL", ct);
            // RPE de fatiga al iniciar, y RPE y foto de cada bloque.
            await EnsureColumnAsync("TrainingSession", "StartFatigueRpe", "int NULL", ct);
            // Intensidad que espera el entrenador (calibración con el RPE del atleta).
            await EnsureColumnAsync("TrainingSession", "PlannedRpe", "int NULL", ct);
            await EnsureColumnAsync("TrainingSession", "PlannedRpeAt", "datetime(6) NULL", ct);
            // Sesión conducida por el entrenador y aciertos que contó él.
            await EnsureColumnAsync("TrainingSession", "StartedByCoachId", "char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL", ct);
            await EnsureColumnAsync("SessionSection", "CoachHits", "int NULL", ct);
            await EnsureColumnAsync("SessionSection", "CoachHitsAt", "datetime(6) NULL", ct);
            // Hora programada (varias sesiones el mismo día).
            await EnsureColumnAsync("TrainingSession", "ScheduledTime", "varchar(5) NULL", ct);

            // Calibración de boccias (atletas BC3): cada bola y sus mediciones altura → distancia.
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `BocciaBall` (
                    `BocciaBallId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `AthleteId`    char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Color`        varchar(10) NOT NULL,
                    `Name`         varchar(60) NOT NULL,
                    `Notes`        varchar(200) NULL,
                    `Selected`     tinyint(1) NOT NULL DEFAULT 0,
                    `CreatedAt`    datetime(6) NOT NULL,
                    `UpdatedAt`    datetime(6) NULL,
                    PRIMARY KEY (`BocciaBallId`),
                    INDEX `IX_BocciaBall_Athlete` (`AthleteId`, `Color`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `BocciaBallCalibration` (
                    `BocciaBallCalibrationId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `BocciaBallId`            char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `RampHeightCm`            double NOT NULL,
                    `DistanceCm`              double NOT NULL,
                    `MeasuredAt`              datetime(6) NOT NULL,
                    PRIMARY KEY (`BocciaBallCalibrationId`),
                    INDEX `IX_BocciaBallCalibration_Ball` (`BocciaBallId`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            // Invitaciones a equipos enviadas a correos que aún no tienen cuenta.
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `TeamEmailInvitation` (
                    `TeamEmailInvitationId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `TeamId`        char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `CoachId`       char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Email`         varchar(150) NOT NULL,
                    `Name`          varchar(100) NULL,
                    `Message`       varchar(300) NULL,
                    `Token`         varchar(64) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
                    `CreatedAt`     datetime(6) NOT NULL,
                    `ExpiresAt`     datetime(6) NOT NULL,
                    `LastSentAt`    datetime(6) NOT NULL,
                    `SentCount`     int NOT NULL DEFAULT 1,
                    `ClaimedAt`     datetime(6) NULL,
                    `ClaimedUserId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL,
                    `CancelledAt`   datetime(6) NULL,
                    PRIMARY KEY (`TeamEmailInvitationId`),
                    UNIQUE INDEX `UX_TeamEmailInvitation_Token` (`Token`),
                    INDEX `IX_TeamEmailInvitation_Email` (`Email`, `ClaimedAt`),
                    INDEX `IX_TeamEmailInvitation_Team` (`TeamId`, `ClaimedAt`),
                    INDEX `IX_TeamEmailInvitation_Coach` (`CoachId`, `LastSentAt`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            await EnsureIndexAsync("TeamEmailInvitation", "IX_TeamEmailInvitation_ClaimedUser", "(`ClaimedUserId`)", ct);
            // Invitaciones pendientes de un equipo (lista del entrenador).
            await EnsureIndexAsync("NotificationMessage", "IX_NotificationMessage_Type_Ref", "(`NotificationTypeId`, `ReferenceId`)", ct);

            // La distancia pasó de metros a centímetros: renombra la columna y convierte lo guardado.
            var hadMeters = await context.Database
                .SqlQueryRaw<int>(
                    "SELECT COUNT(*) AS `Value` FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'BocciaBallCalibration' AND COLUMN_NAME = 'DistanceM'")
                .SingleAsync(ct);
            if (hadMeters > 0)
            {
                await context.Database.ExecuteSqlRawAsync(
                    "ALTER TABLE `BocciaBallCalibration` CHANGE COLUMN `DistanceM` `DistanceCm` double NOT NULL", ct);
                await context.Database.ExecuteSqlRawAsync(
                    "UPDATE `BocciaBallCalibration` SET `DistanceCm` = `DistanceCm` * 100 WHERE `DistanceCm` <= 12.5", ct);
                logger.LogInformation("BocciaBallCalibration: DistanceM (m) → DistanceCm (cm)");
            }

            // Índices para las consultas más frecuentes (agenda, en vivo, racha, evaluaciones).
            // Las claves foráneas ya tienen índice en InnoDB; estos cubren los filtros compuestos.
            await EnsureIndexAsync("TrainingSession", "IX_TrainingSession_Micro_Day", "(`MicrocycleId`, `DayOfWeek`, `Status`)", ct);
            await EnsureIndexAsync("TrainingSession", "IX_TrainingSession_Status_Start", "(`Status`, `StartTime`)", ct);
            await EnsureIndexAsync("Microcycle", "IX_Microcycle_Macro_Dates", "(`MacrocycleId`, `StartDate`, `EndDate`)", ct);
            await EnsureIndexAsync("Macrocycle", "IX_Macrocycle_Athlete", "(`AthleteId`, `StartDate`)", ct);
            await EnsureIndexAsync("Macrocycle", "IX_Macrocycle_Coach", "(`CoachId`)", ct);
            await EnsureIndexAsync("Macrocycle", "IX_Macrocycle_Team", "(`TeamId`)", ct);
            await EnsureIndexAsync("TeamUser", "IX_TeamUser_User_Team", "(`UserId`, `TeamId`, `Status`)", ct);
            await EnsureIndexAsync("SaremasThrow", "IX_SaremasThrow_Eval_Athlete", "(`SaremasEvalId`, `AthleteId`)", ct);
            await EnsureIndexAsync("EvaluationDetailStrength", "IX_EvalDetailStrength_Assess_Athlete", "(`AssessStrengthId`, `AthleteId`)", ct);
            await EnsureIndexAsync("EvaluationDetailDirection", "IX_EvalDetailDirection_Assess_Athlete", "(`AssessDirectionId`, `AthleteId`)", ct);
            await EnsureColumnAsync("SessionPart", "AthleteRpe", "int NULL", ct);
            await EnsureColumnAsync("SessionPart", "RpeAt", "datetime(6) NULL", ct);
            await EnsureColumnAsync("SessionPart", "PhotoEvidence", "varchar(500) NULL", ct);
            // Autoevaluación del atleta y calificación del entrenador de cada bloque (comparación).
            await EnsureColumnAsync("SessionPart", "AthleteScore", "int NULL", ct);
            await EnsureColumnAsync("SessionPart", "CoachRpe", "int NULL", ct);
            await EnsureColumnAsync("SessionPart", "CoachScore", "int NULL", ct);
            await EnsureColumnAsync("SessionPart", "CoachNote", "varchar(500) NULL", ct);
            await EnsureColumnAsync("SessionPart", "CoachRatedAt", "datetime(6) NULL", ct);
            await EnsureColumnAsync("SessionPart", "CoachRatedById", "char(36) CHARACTER SET ascii COLLATE ascii_general_ci NULL", ct);
            await EnsureColumnAsync("TrainingSession", "AthleteSatisfaction", "int NULL", ct);
            await EnsureColumnAsync("TrainingSession", "AthleteFeedback", "text NULL", ct);
            await EnsureColumnAsync("TrainingSession", "FeedbackAt", "datetime(6) NULL", ct);
            // Datos personales y deportivos del usuario.
            await EnsureColumnAsync("User", "BirthDate", "datetime(6) NULL", ct);
            await EnsureColumnAsync("User", "Gender", "varchar(10) NULL", ct);
            await EnsureColumnAsync("User", "DocumentType", "varchar(5) NULL", ct);
            await EnsureColumnAsync("User", "Phone", "varchar(30) NULL", ct);
            await EnsureColumnAsync("User", "EmergencyContactName", "varchar(100) NULL", ct);
            await EnsureColumnAsync("User", "EmergencyContactPhone", "varchar(30) NULL", ct);
            await EnsureColumnAsync("User", "DominantHand", "varchar(10) NULL", ct);
            await EnsureColumnAsync("User", "SportAssistant", "varchar(100) NULL", ct);
            await EnsureColumnAsync("User", "Club", "varchar(120) NULL", ct);
            // Tallas y medidas para la implementación deportiva.
            await EnsureColumnAsync("User", "HeightCm", "double NULL", ct);
            await EnsureColumnAsync("User", "WeightKg", "double NULL", ct);
            await EnsureColumnAsync("User", "ShirtSize", "varchar(10) NULL", ct);
            await EnsureColumnAsync("User", "JacketSize", "varchar(10) NULL", ct);
            await EnsureColumnAsync("User", "PantsSize", "varchar(10) NULL", ct);
            await EnsureColumnAsync("User", "ShoeSize", "varchar(6) NULL", ct);
            await EnsureColumnAsync("User", "SizeNotes", "varchar(300) NULL", ct);
            // Cuentas eliminadas desde el back office (datos personales borrados).
            await EnsureColumnAsync("User", "DeletedAt", "datetime(6) NULL", ct);
            // Tokens de notificaciones push (Firebase Cloud Messaging).
            await context.Database.ExecuteSqlRawAsync("""
                CREATE TABLE IF NOT EXISTS `UserPushToken` (
                    `UserPushTokenId` char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `UserId`     char(36) CHARACTER SET ascii COLLATE ascii_general_ci NOT NULL,
                    `Token`      varchar(512) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
                    `Platform`   varchar(10) NOT NULL,
                    `CreatedAt`  datetime(6) NOT NULL,
                    `LastSeenAt` datetime(6) NOT NULL,
                    PRIMARY KEY (`UserPushTokenId`),
                    UNIQUE INDEX `UX_UserPushToken_Token` (`Token`),
                    INDEX `IX_UserPushToken_User` (`UserId`, `LastSeenAt`)
                ) CHARACTER SET = utf8mb4;
                """, ct);
            // División política (ISO 3166-1/2 + DIVIPOLA).
            foreach (var table in new[] { "User", "Team" })
            {
                await EnsureColumnAsync(table, "CountryCode", "varchar(2) NULL", ct);
                await EnsureColumnAsync(table, "SubdivisionCode", "varchar(10) NULL", ct);
                await EnsureColumnAsync(table, "MunicipalityCode", "varchar(10) NULL", ct);
                // Antes era varchar(5) (solo DIVIPOLA); los códigos IBGE de Brasil tienen 7 dígitos.
                await WidenColumnAsync(table, "MunicipalityCode", 10, "varchar(10) NULL", ct);
                await EnsureColumnAsync(table, "City", "varchar(100) NULL", ct);
                await EnsureIndexAsync(table, $"IX_{table}_Geo", "(`CountryCode`, `SubdivisionCode`)", ct);
            }
            foreach (var table in new[] { "MacrocycleEvent", "TeamMacrocycleEvent", "AthleteAchievement" })
                await EnsureColumnAsync(table, "PlaceCode", "varchar(10) NULL", ct);
            return created;
        }

        private async Task EnsureColumnAsync(string table, string column, string definition, CancellationToken ct)
        {
            var count = await context.Database
                .SqlQueryRaw<int>(
                    "SELECT COUNT(*) AS `Value` FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = {0} AND COLUMN_NAME = {1}",
                    table, column)
                .SingleAsync(ct);
            if (count > 0) return;
            // table/column/definition son constantes de este archivo, no datos del usuario.
#pragma warning disable EF1002
            await context.Database.ExecuteSqlRawAsync($"ALTER TABLE `{table}` ADD COLUMN `{column}` {definition}", ct);
#pragma warning restore EF1002
            logger.LogInformation("Columna {Table}.{Column} creada", table, column);
        }

        /// <summary>ES: Amplía una columna de texto si hoy es más corta que <paramref name="length"/>.</summary>
        private async Task WidenColumnAsync(string table, string column, int length, string definition, CancellationToken ct)
        {
            var current = await context.Database
                .SqlQueryRaw<long>(
                    "SELECT CAST(COALESCE(MAX(CHARACTER_MAXIMUM_LENGTH), 0) AS SIGNED) AS `Value` FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = {0} AND COLUMN_NAME = {1}",
                    table, column)
                .SingleAsync(ct);
            if (current == 0 || current >= length) return;
#pragma warning disable EF1002
            await context.Database.ExecuteSqlRawAsync($"ALTER TABLE `{table}` MODIFY COLUMN `{column}` {definition}", ct);
#pragma warning restore EF1002
            logger.LogInformation("Columna {Table}.{Column} ampliada a {Length}", table, column, length);
        }

        private async Task EnsureIndexAsync(string table, string index, string columns, CancellationToken ct)
        {
            var count = await context.Database
                .SqlQueryRaw<int>(
                    "SELECT COUNT(*) AS `Value` FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = {0} AND INDEX_NAME = {1}",
                    table, index)
                .SingleAsync(ct);
            if (count > 0) return;
#pragma warning disable EF1002
            await context.Database.ExecuteSqlRawAsync($"CREATE INDEX `{index}` ON `{table}` {columns}", ct);
#pragma warning restore EF1002
            logger.LogInformation("Índice {Table}.{Index} creado", table, index);
        }

        // ── División política ─────────────────────────────────────────────

        /// <summary>
        /// ES: Asigna códigos del catálogo a usuarios y equipos que solo tienen el país/región en
        /// texto ("Colombia" → CO, "Córdoba" → CO-COR). Lo que no se reconoce queda como texto.
        /// Solo toca filas sin CountryCode, así que es idempotente.
        /// </summary>
        private async Task BackfillGeoAsync(CancellationToken ct)
        {
            var geo = BocciaCoaching.Services.Geo.GeoCatalog.Current;
            if (geo == null) return;

            var users = await context.Users
                .Where(u => u.CountryCode == null && u.Country != null && u.Country != "")
                .ToListAsync(ct);
            foreach (var u in users)
            {
                var (place, _) = geo.Normalize(null, null, null, null, countryText: u.Country);
                if (place.CountryCode == null) continue;
                u.CountryCode = place.CountryCode;
                u.Country = place.CountryName;
            }

            var teams = await context.Teams
                .Where(t => t.CountryCode == null && ((t.Country != null && t.Country != "") || (t.Region != null && t.Region != "")))
                .ToListAsync(ct);
            foreach (var t in teams)
            {
                // Equipos sin país pero con una región de Colombia ("Córdoba").
                var noCountry = string.IsNullOrWhiteSpace(t.Country);
                var (place, _) = geo.Normalize(null, null, null, null, noCountry ? "CO" : t.Country, t.Region);
                if (place.CountryCode == null || (noCountry && place.SubdivisionCode == null)) continue;
                t.CountryCode = place.CountryCode;
                t.SubdivisionCode = place.SubdivisionCode;
                t.Country = place.CountryName;
                if (place.SubdivisionName != null) t.Region = place.SubdivisionName;
            }

            var changed = await context.SaveChangesAsync(ct);
            if (changed > 0)
                logger.LogInformation("División política: {Users} usuarios y {Teams} equipos revisados, {Changed} actualizados",
                    users.Count, teams.Count, changed);
        }

        private Task<int> BackfillAthletesAsync(CancellationToken ct) =>
            context.Database.ExecuteSqlRawAsync("""
                INSERT INTO `AthletesToEvaluated` (`AthletesToEvaluatedId`, `CoachId`, `AthleteId`, `AssessStrengthId`)
                SELECT UUID(), a.`CoachId`, d.`AthleteId`, d.`AssessStrengthId`
                FROM (SELECT DISTINCT `AssessStrengthId`, `AthleteId` FROM `EvaluationDetailStrength`) d
                JOIN `AssessStrength` a ON a.`AssessStrengthId` = d.`AssessStrengthId`
                WHERE NOT EXISTS (
                    SELECT 1 FROM `AthletesToEvaluated` x
                    WHERE x.`AssessStrengthId` = d.`AssessStrengthId` AND x.`AthleteId` = d.`AthleteId`)
                """, ct);

        private Task<int> FillDirectionDeviationsAsync(CancellationToken ct) =>
            context.EvaluationDetailDirections
                .Where(d => !d.DeviatedLeft && !d.DeviatedRight && d.ScoreObtained != null
                            && d.ScoreObtained < 5 && d.CoordinateX > 0)
                .ExecuteUpdateAsync(s => s
                    .SetProperty(d => d.DeviatedLeft, d => d.CoordinateX < 50)
                    .SetProperty(d => d.DeviatedRight, d => d.CoordinateX >= 50), ct);

        // ── Fuerza ────────────────────────────────────────────────────────

        private async Task RecalculateStrengthAsync(StatisticsMaintenanceResult result, CancellationToken ct)
        {
            var details = await (
                from d in context.EvaluationDetailStrengths.AsNoTracking()
                join a in context.AssessStrengths.AsNoTracking() on d.AssessStrengthId equals a.AssessStrengthId
                where !CancelledStates.Contains(a.State!)
                select new { d.AssessStrengthId, d.AthleteId, d.ThrowOrder, d.Hand, d.TargetDistance, d.ScoreObtained })
                .ToListAsync(ct);

            var stats = await context.StrengthStatistics.ToListAsync(ct);
            var statsByKey = stats.ToLookup(s => (s.AssessStrengthId, s.AthleteId));

            foreach (var g in details.GroupBy(d => (d.AssessStrengthId, d.AthleteId)))
            {
                // Un lanzamiento por número de orden y mano (el último registrado si se corrigió).
                var throws = g.GroupBy(d => (d.ThrowOrder, d.Hand)).Select(x => x.Last())
                    .Select(d => (d.TargetDistance, d.ScoreObtained)).ToList();

                var existing = statsByKey[g.Key].ToList();
                if (existing.Count == 0)
                {
                    if (throws.Count < StrengthStatsCalculator.TotalThrows) continue;
                    var created = new StrengthStatistics { AssessStrengthId = g.Key.AssessStrengthId, AthleteId = g.Key.AthleteId };
                    StrengthStatsCalculator.Fill(created, throws);
                    context.StrengthStatistics.Add(created);
                    result.StrengthCreated++;
                    continue;
                }

                var fresh = new StrengthStatistics();
                StrengthStatsCalculator.Fill(fresh, throws);
                foreach (var s in existing)
                {
                    if (Same(s, fresh)) continue;
                    StrengthStatsCalculator.Fill(s, throws);
                    result.StrengthUpdated++;
                }
            }
            await context.SaveChangesAsync(ct);
        }

        private static bool Same(StrengthStatistics a, StrengthStatistics b) =>
            a.EffectivenessPercentage.Equals(b.EffectivenessPercentage) && a.AccuracyPercentage.Equals(b.AccuracyPercentage)
            && a.EffectiveThrow == b.EffectiveThrow && a.FailedThrow == b.FailedThrow
            && a.ShortEffectivenessPercentage.Equals(b.ShortEffectivenessPercentage)
            && a.MediumEffectivenessPercentage.Equals(b.MediumEffectivenessPercentage)
            && a.LongEffectivenessPercentage.Equals(b.LongEffectivenessPercentage)
            && a.ShortAccuracyPercentage.Equals(b.ShortAccuracyPercentage)
            && a.MediumAccuracyPercentage.Equals(b.MediumAccuracyPercentage)
            && a.LongAccuracyPercentage.Equals(b.LongAccuracyPercentage);

        // ── Dirección ─────────────────────────────────────────────────────

        private async Task RecalculateDirectionAsync(StatisticsMaintenanceResult result, CancellationToken ct)
        {
            var details = await (
                from d in context.EvaluationDetailDirections.AsNoTracking()
                join a in context.AssessDirections.AsNoTracking() on d.AssessDirectionId equals a.AssessDirectionId
                where !CancelledStates.Contains(a.State!)
                select new { d.AssessDirectionId, d.AthleteId, d.ThrowOrder, d.Hand, d.TargetDistance, d.ScoreObtained, d.DeviatedLeft, d.DeviatedRight })
                .ToListAsync(ct);

            var stats = await context.DirectionStatistics.ToListAsync(ct);
            var statsByKey = stats.ToLookup(s => (s.AssessDirectionId, s.AthleteId));

            foreach (var g in details.GroupBy(d => (d.AssessDirectionId, d.AthleteId)))
            {
                var list = g.GroupBy(d => (d.ThrowOrder, d.Hand)).Select(x => x.Last()).ToList();
                var throws = list.Select(d => (d.TargetDistance, d.ScoreObtained)).ToList();

                void Fill(DirectionStatistics s)
                {
                    StrengthStatsCalculator.Fill(s, throws);
                    var total = Math.Max(list.Count, 1);
                    s.TotalDeviatedLeft = list.Count(d => d.DeviatedLeft);
                    s.TotalDeviatedRight = list.Count(d => d.DeviatedRight);
                    s.DeviatedLeftPercentage = StrengthStatsCalculator.Percent(s.TotalDeviatedLeft, total);
                    s.DeviatedRightPercentage = StrengthStatsCalculator.Percent(s.TotalDeviatedRight, total);
                    s.ShortDeviatedLeft = list.Count(d => StrengthStatsCalculator.IsShort(d.TargetDistance) && d.DeviatedLeft);
                    s.ShortDeviatedRight = list.Count(d => StrengthStatsCalculator.IsShort(d.TargetDistance) && d.DeviatedRight);
                    s.MediumDeviatedLeft = list.Count(d => StrengthStatsCalculator.IsMedium(d.TargetDistance) && d.DeviatedLeft);
                    s.MediumDeviatedRight = list.Count(d => StrengthStatsCalculator.IsMedium(d.TargetDistance) && d.DeviatedRight);
                    s.LongDeviatedLeft = list.Count(d => StrengthStatsCalculator.IsLong(d.TargetDistance) && d.DeviatedLeft);
                    s.LongDeviatedRight = list.Count(d => StrengthStatsCalculator.IsLong(d.TargetDistance) && d.DeviatedRight);
                }

                var existing = statsByKey[g.Key].ToList();
                if (existing.Count == 0)
                {
                    if (throws.Count < StrengthStatsCalculator.TotalThrows) continue;
                    var created = new DirectionStatistics { AssessDirectionId = g.Key.AssessDirectionId, AthleteId = g.Key.AthleteId };
                    Fill(created);
                    context.DirectionStatistics.Add(created);
                    result.DirectionCreated++;
                    continue;
                }

                foreach (var s in existing)
                {
                    var before = (s.EffectivenessPercentage, s.AccuracyPercentage, s.TotalDeviatedLeft, s.TotalDeviatedRight, s.LongEffectivenessPercentage);
                    Fill(s);
                    if (before != (s.EffectivenessPercentage, s.AccuracyPercentage, s.TotalDeviatedLeft, s.TotalDeviatedRight, s.LongEffectivenessPercentage))
                        result.DirectionUpdated++;
                }
            }
            await context.SaveChangesAsync(ct);
        }
    }

    /// <summary>
    /// ES: Ejecuta <see cref="StatisticsMaintenanceService"/> una vez al iniciar la API (en segundo
    /// plano, sin retrasar el arranque). Se desactiva con
    /// <c>Maintenance:RecalculateStatisticsOnStartup = false</c>.
    /// </summary>
    public sealed class StatisticsMaintenanceHostedService(
        IServiceScopeFactory scopeFactory,
        IConfiguration configuration,
        ILogger<StatisticsMaintenanceHostedService> logger) : BackgroundService
    {
        protected override async Task ExecuteAsync(CancellationToken stoppingToken)
        {
            if (!configuration.GetValue("Maintenance:RecalculateStatisticsOnStartup", true))
                return;

            try
            {
                await Task.Delay(TimeSpan.FromSeconds(5), stoppingToken);
                using var scope = scopeFactory.CreateScope();
                var service = scope.ServiceProvider.GetRequiredService<IStatisticsMaintenanceService>();
                await service.RunAsync(stoppingToken);
            }
            catch (OperationCanceledException)
            {
                // La API se está deteniendo.
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "No se pudo ejecutar el mantenimiento de estadísticas al iniciar.");
            }
        }
    }
}
