// Contratos de la API BocciaCoaching (ver BocciaCoaching/docs/BACKOFFICE.md y AUTH.md).

export interface ApiResponse<T> {
  success: boolean;
  message: string;
  data: T;
}

export interface PagedResult<T> {
  items: T[];
  page: number;
  pageSize: number;
  totalItems: number;
  totalPages: number;
}

// ---------- Auth ----------
export interface AuthTokens {
  tokenType: string;
  accessToken: string;
  accessTokenExpiresAt: string;
  refreshToken: string;
  refreshTokenExpiresAt: string;
}

export interface LoginResponse {
  userId: string;
  firstName?: string | null;
  lastName?: string | null;
  email?: string | null;
  image?: string | null;
  rolId: string;
  tokens?: AuthTokens | null;
  mustChangePassword: boolean;
}

export type RoleName = 'Admin' | 'Coach' | 'Athlete' | 'Support';
export const ALL_ROLES: RoleName[] = ['Admin', 'Support', 'Coach', 'Athlete'];

// ---------- Usuarios ----------
export interface AdminUserListItem {
  userId: string;
  firstName?: string | null;
  lastName?: string | null;
  email?: string | null;
  dni?: string | null;
  roles: RoleName[];
  isActive: boolean;
  mustChangePassword: boolean;
  lastLoginAt?: string | null;
  createdAt: string;
  /** Plan de la suscripción activa. null = usa el plan por defecto. */
  planName?: string | null;
  /** Ubicación para mostrar ("Montería, Córdoba, Colombia"). */
  location?: string | null;
  /** País ISO 3166-1 alfa-2. */
  countryCode?: string | null;
}

export interface AdminUserDetail extends AdminUserListItem {
  address?: string | null;
  country?: string | null;
  /** Departamento/estado ISO 3166-2. */
  subdivisionCode?: string | null;
  /** Municipio DIVIPOLA (Colombia). */
  municipalityCode?: string | null;
  city?: string | null;
  category?: string | null;
  image?: string | null;
  /** Fecha en la que empezó en la boccia. */
  seniority?: string | null;
  birthDate?: string | null;
  gender?: string | null;
  documentType?: string | null;
  phone?: string | null;
  emergencyContactName?: string | null;
  emergencyContactPhone?: string | null;
  dominantHand?: string | null;
  sportAssistant?: string | null;
  club?: string | null;
  /** Tallas y medidas (implementación deportiva). */
  heightCm?: number | null;
  weightKg?: number | null;
  shirtSize?: string | null;
  jacketSize?: string | null;
  pantsSize?: string | null;
  shoeSize?: string | null;
  sizeNotes?: string | null;
  status?: boolean | null;
  disabledAt?: string | null;
  disabledReason?: string | null;
  updatedAt?: string | null;
  activeSessions: number;
  teamsCount: number;
}

export interface AdminUserQuery {
  search?: string;
  role?: RoleName | '';
  active?: boolean | null;
  planId?: string;
  /** Filtro por país (ISO 3166-1) y departamento/estado (ISO 3166-2). */
  countryCode?: string;
  subdivisionCode?: string;
  page?: number;
  pageSize?: number;
}

/** Códigos de ubicación que aceptan la creación y edición de usuarios. */
export interface GeoCodes {
  countryCode?: string | null;
  subdivisionCode?: string | null;
  municipalityCode?: string | null;
  city?: string | null;
}

export interface AdminCreateUser extends GeoCodes {
  firstName: string;
  lastName?: string | null;
  email: string;
  dni?: string | null;
  country?: string | null;
  roles: RoleName[];
}

export interface AdminUpdateUser extends GeoCodes {
  firstName: string;
  lastName?: string | null;
  email: string;
  dni?: string | null;
  address?: string | null;
  country?: string | null;
  category?: string | null;
}

export interface AdminCreatedUser {
  user: AdminUserDetail;
  temporaryPassword: string;
}

export interface AdminTemporaryPassword {
  userId: string;
  temporaryPassword: string;
  mustChangePassword: boolean;
}

// ---------- Plan de suscripción del usuario (asignación manual) ----------
export interface AdminSubscriptionItem {
  subscriptionId: string;
  subscriptionTypeId: string;
  planName: string;
  status: string;
  startDate: string;
  endDate?: string | null;
  canceledAt?: string | null;
  isTrial: boolean;
  trialEndDate?: string | null;
  isAnnual: boolean;
  /** Pagada con Stripe (no asignada a mano). */
  isPaid: boolean;
  /** Activa pero vencida: el usuario cae al plan por defecto. */
  isExpired: boolean;
  notes?: string | null;
  createdAt: string;
}

export interface AdminUserSubscription {
  current?: AdminSubscriptionItem | null;
  effectivePlanId?: string | null;
  effectivePlanName?: string | null;
  usingDefaultPlan: boolean;
  history: AdminSubscriptionItem[];
}

export interface AdminAssignPlan {
  subscriptionTypeId: string;
  /** ISO UTC. null = sin vencimiento. */
  endDate: string | null;
  isTrial: boolean;
  notes?: string | null;
  replacePaid: boolean;
}

// ---------- Dashboard ----------
export interface BackOfficeDashboard {
  totalUsers: number;
  disabledUsers: number;
  newUsersLast30Days: number;
  activeUsersLast30Days: number;
  usersByRole: Record<string, number>;
  openPqrs: number;
  overduePqrs: number;
  pqrsDueInNext3BusinessDays: number;
  pqrsByStatus: Record<string, number>;
  pqrsByType: Record<string, number>;
  openTickets: number;
  overdueTickets: number;
  unassignedTickets: number;
  ticketsByStatus: Record<string, number>;
  openTicketsByPriority: Record<string, number>;
}

// ---------- PQRS ----------
export type PqrsType = 'Peticion' | 'Queja' | 'Reclamo' | 'Sugerencia';
export type PqrsStatus = 'Radicada' | 'EnTramite' | 'Respondida' | 'Cerrada';
export type PqrsEventType =
  | 'Created'
  | 'StatusChanged'
  | 'Assigned'
  | 'Responded'
  | 'Comment'
  | 'InternalNote'
  | 'Reopened';

export const PQRS_TYPES: PqrsType[] = ['Peticion', 'Queja', 'Reclamo', 'Sugerencia'];
export const PQRS_STATUSES: PqrsStatus[] = ['Radicada', 'EnTramite', 'Respondida', 'Cerrada'];

/** Transiciones que acepta PUT /admin/pqrs/{id}/status (Respondida solo vía /respond). */
export const PQRS_TRANSITIONS: Record<PqrsStatus, PqrsStatus[]> = {
  Radicada: ['EnTramite', 'Cerrada'],
  EnTramite: ['Cerrada'],
  Respondida: ['EnTramite', 'Cerrada'],
  Cerrada: ['EnTramite'],
};

export interface PqrsQuery {
  status?: PqrsStatus | '';
  type?: PqrsType | '';
  search?: string;
  assignedToId?: string;
  unassigned?: boolean;
  overdue?: boolean;
  openOnly?: boolean;
  page?: number;
  pageSize?: number;
}

export interface PqrsListItem {
  pqrsId: string;
  filingNumber: string;
  type: PqrsType;
  status: PqrsStatus;
  subject: string;
  createdAt: string;
  dueDate: string;
  isOverdue: boolean;
  businessDaysRemaining?: number | null;
  requesterName?: string | null;
  assignedToId?: string | null;
  assignedToName?: string | null;
  respondedAt?: string | null;
}

export interface PqrsEvent {
  pqrsEventId: string;
  type: PqrsEventType;
  fromStatus?: PqrsStatus | null;
  toStatus?: PqrsStatus | null;
  message?: string | null;
  isInternal: boolean;
  isFromRequester: boolean;
  authorName?: string | null;
  createdAt: string;
}

export interface PqrsDetail extends PqrsListItem {
  description: string;
  requesterId: string;
  requesterEmail?: string | null;
  response?: string | null;
  closedAt?: string | null;
  updatedAt?: string | null;
  events: PqrsEvent[];
}

// ---------- Tickets ----------
export type TicketCategory = 'Cuenta' | 'Suscripcion' | 'ErrorTecnico' | 'Evaluaciones' | 'Otro';
export type TicketPriority = 'Baja' | 'Media' | 'Alta' | 'Urgente';
export type TicketStatus = 'Abierto' | 'EnProgreso' | 'EsperandoUsuario' | 'Resuelto' | 'Cerrado';

export const TICKET_CATEGORIES: TicketCategory[] = ['Cuenta', 'Suscripcion', 'ErrorTecnico', 'Evaluaciones', 'Otro'];
export const TICKET_PRIORITIES: TicketPriority[] = ['Urgente', 'Alta', 'Media', 'Baja'];
export const TICKET_STATUSES: TicketStatus[] = ['Abierto', 'EnProgreso', 'EsperandoUsuario', 'Resuelto', 'Cerrado'];

export interface TicketQuery {
  status?: TicketStatus | '';
  priority?: TicketPriority | '';
  category?: TicketCategory | '';
  search?: string;
  assignedToId?: string;
  unassigned?: boolean;
  overdue?: boolean;
  openOnly?: boolean;
  page?: number;
  pageSize?: number;
}

export interface TicketListItem {
  ticketId: string;
  ticketNumber: string;
  subject: string;
  category: TicketCategory;
  priority: TicketPriority;
  status: TicketStatus;
  createdAt: string;
  updatedAt?: string | null;
  dueAt: string;
  isOverdue: boolean;
  firstResponseAt?: string | null;
  requesterName?: string | null;
  assignedToId?: string | null;
  assignedToName?: string | null;
}

export interface TicketMessage {
  ticketMessageId: string;
  body: string;
  isInternal: boolean;
  isSystem: boolean;
  isFromRequester: boolean;
  authorName?: string | null;
  createdAt: string;
  /** Imágenes adjuntas a este mensaje (detalle en TicketDetail.attachments). */
  attachmentIds?: string[];
}

/** Imagen adjunta a un ticket. ticketMessageId null = adjunta al crear el ticket. */
export interface TicketAttachment {
  attachmentId: string;
  ticketMessageId?: string | null;
  fileName: string;
  contentType: string;
  sizeBytes: number;
  fromRequester: boolean;
  createdAt: string;
}

/** Imagen a enviar con una respuesta (data URL). */
export interface TicketAttachmentUpload {
  fileName: string;
  dataUrl: string;
}

export interface TicketDetail extends TicketListItem {
  description: string;
  requesterId: string;
  requesterEmail?: string | null;
  resolvedAt?: string | null;
  closedAt?: string | null;
  messages: TicketMessage[];
  attachments?: TicketAttachment[];
}

// ---------- Planes de suscripción ----------
export interface SubscriptionType {
  subscriptionTypeId: string;
  name: string;
  description?: string | null;
  monthlyPrice: number;
  annualPrice?: number | null;
  features?: string | null;
  teamLimit?: number | null;
  athleteLimit?: number | null;
  monthlyEvaluationLimit?: number | null;
  hasAdvancedStatistics: boolean;
  hasPremiumChat: boolean;
  isDefault: boolean;
}

export type SubscriptionTypeInput = Omit<SubscriptionType, 'subscriptionTypeId' | 'isDefault'>;

// ---------- Funcionalidades por plan (GET /api/v1/features/catalog) ----------
export interface FeatureDefinition {
  key: string;
  role: 'Coach' | 'Athlete' | string;
  group: string;
  name: string;
  description: string;
  isCore: boolean;
  /** Revisión del catálogo en que se agregó. */
  since?: number;
}

/** Formato guardado en SubscriptionType.features. */
export interface PlanFeaturesDoc {
  version: number;
  /** Revisión del catálogo con la que se guardó el plan (las funcionalidades más nuevas quedan pendientes). */
  catalogRevision?: number;
  features: string[];
}

/** Revisión del catálogo con la que se guardó el plan (1 si no la tiene). */
export function planCatalogRevision(raw: string | null | undefined): number {
  if (!raw?.trim()) return 1;
  try {
    const doc = JSON.parse(raw) as Partial<PlanFeaturesDoc>;
    return typeof doc?.catalogRevision === 'number' ? doc.catalogRevision : 1;
  } catch {
    return 1;
  }
}

/**
 * Funcionalidades agregadas después de la última vez que se guardó el plan: aún no se ha decidido
 * si van en él (mientras tanto la API las deja habilitadas). Vacío si el plan no está configurado.
 */
export function pendingFeatures(raw: string | null | undefined, catalog: FeatureDefinition[]): FeatureDefinition[] {
  if (parsePlanFeatures(raw) === null) return [];
  const rev = planCatalogRevision(raw);
  return catalog.filter((f) => !f.isCore && (f.since ?? 1) > rev);
}

/** Lee features del plan. null = plan sin configurar (todo habilitado). */
export function parsePlanFeatures(raw: string | null | undefined): string[] | null {
  if (!raw?.trim()) return null;
  try {
    const doc = JSON.parse(raw) as Partial<PlanFeaturesDoc>;
    return Array.isArray(doc?.features) ? doc.features.filter((k): k is string => typeof k === 'string') : null;
  } catch {
    return null;
  }
}

/** Persona del equipo (Admin o Support) a la que se puede asignar un caso. */
export interface StaffMember {
  userId: string;
  name: string;
}

// ---------- Indicadores de la app ----------
export type EvaluationKind = 'strength' | 'direction' | 'saremas';
export type EvaluationState = 'pending' | 'completed' | 'cancelled';

export const EVALUATION_KINDS: EvaluationKind[] = ['strength', 'direction', 'saremas'];
export const EVALUATION_STATES: EvaluationState[] = ['pending', 'completed', 'cancelled'];

export interface EvaluationKindIndicator {
  kind: EvaluationKind;
  label: string;
  total: number;
  pending: number;
  completed: number;
  cancelled: number;
  completionRate: number;
  completedLast30Days: number;
  athletesEvaluated: number;
  teamsEvaluated: number;
  stalePending: number;
}

export interface MonthlyEvaluations {
  month: string;
  strength: number;
  direction: number;
  saremas: number;
  completed: number;
}

export interface AppIndicators {
  generatedAt: string;
  from?: string | null;
  to?: string | null;
  evaluations: EvaluationKindIndicator[];
  totalEvaluations: number;
  pendingEvaluations: number;
  completedEvaluations: number;
  cancelledEvaluations: number;
  totalTeams: number;
  activeTeams: number;
  teamsWithEvaluations: number;
  coaches: number;
  athletes: number;
  totalMacrocycles: number;
  activeMacrocycles: number;
  finishedMacrocycles: number;
  upcomingMacrocycles: number;
  trainingSessionsByStatus: Record<string, number>;
  totalTrainingSessions: number;
  wellnessAssessments: number;
  wellnessLast7Days: number;
  athletesReportingWellness30Days: number;
  monthly: MonthlyEvaluations[];
}

export interface IndicatorsRange {
  from?: string;
  to?: string;
}

export interface AdminEvaluationQuery extends IndicatorsRange {
  kind?: EvaluationKind | '';
  state?: EvaluationState | '';
  search?: string;
  teamId?: string;
  stale?: boolean | null;
  page?: number;
  pageSize?: number;
}

export interface AdminEvaluationItem {
  evaluationId: string;
  kind: EvaluationKind;
  kindLabel: string;
  description: string | null;
  evaluationDate: string;
  state: EvaluationState;
  teamId: string;
  teamName: string | null;
  coachId: string;
  coachName: string | null;
  coachEmail: string | null;
  athletesCount: number;
  throwsCount: number;
  expectedThrows: number;
  progress: number;
  createdAt: string;
  updatedAt: string | null;
}

export type TeamActivitySort = 'evaluations' | 'pending' | 'athletes' | 'name' | 'recent';

export interface AdminTeamActivityQuery {
  search?: string;
  withPending?: boolean | null;
  sort?: TeamActivitySort | '';
  /** Filtro por país (ISO 3166-1) y departamento/estado (ISO 3166-2). */
  countryCode?: string;
  subdivisionCode?: string;
  page?: number;
  pageSize?: number;
}

export interface AdminTeamActivity {
  teamId: string;
  teamName: string | null;
  country: string | null;
  /** Departamento/estado (nombre). */
  region?: string | null;
  countryCode?: string | null;
  subdivisionCode?: string | null;
  active: boolean;
  coachName: string | null;
  coachEmail: string | null;
  athletes: number;
  strengthCompleted: number;
  strengthPending: number;
  directionCompleted: number;
  directionPending: number;
  saremasCompleted: number;
  saremasPending: number;
  totalEvaluations: number;
  lastEvaluationAt: string | null;
  createdAt: string;
}

export interface AdminEvaluationDeleted {
  evaluationId: string;
  kind: EvaluationKind;
  kindLabel: string;
  description: string | null;
  teamName: string | null;
  throwsDeleted: number;
  athletesDeleted: number;
  statisticsDeleted: number;
}

// ---------- Finanzas ----------
/** Montos en centavos de la moneda configurada. */
export interface MonthlyRevenue {
  month: string;
  gross: number;
  refunds: number;
  net: number;
  payments: number;
  newSubscriptions: number;
  cancellations: number;
}

export interface PlanRevenue {
  planId: string;
  planName: string;
  priceMonthly: number;
  priceAnnual: number | null;
  syncedWithStripe: boolean;
  activeSubscriptions: number;
  payingSubscriptions: number;
  mrr: number;
  revenueInPeriod: number;
}

export interface FinanceSummary {
  currency: string;
  from: string;
  to: string;
  generatedAt: string;
  grossRevenue: number;
  refunds: number;
  netRevenue: number;
  successfulPayments: number;
  failedPayments: number;
  failedAmount: number;
  previousNetRevenue: number;
  netRevenueGrowth: number | null;
  mrr: number;
  arr: number;
  payingSubscriptions: number;
  arpu: number;
  manualPaidSubscriptions: number;
  manualPotentialMrr: number;
  freeSubscriptions: number;
  trialSubscriptions: number;
  pastDueSubscriptions: number;
  newPaidSubscriptions: number;
  canceledPaidSubscriptions: number;
  churnRate: number;
  monthly: MonthlyRevenue[];
  byPlan: PlanRevenue[];
  subscriptionsByStatus: Record<string, number>;
  paymentsByStatus: Record<string, number>;
  otherCurrencyPayments: number;
}

export interface StripeStatus {
  configured: boolean;
  liveMode: boolean;
  hasPublishableKey: boolean;
  hasWebhookSecret: boolean;
  currency: string;
  webhookPath: string;
  plansTotal: number;
  plansSynced: number;
  pendingSteps: string[];
}

export interface StripeSyncResult {
  productsCreated: number;
  pricesCreated: number;
  plansSkipped: number;
  messages: string[];
}

export type PaymentStatus = 'succeeded' | 'failed' | 'pending' | 'refunded' | 'canceled';

export interface FinancePaymentQuery {
  status?: string;
  planId?: string;
  search?: string;
  from?: string;
  to?: string;
  page?: number;
  pageSize?: number;
}

export interface FinancePaymentItem {
  paymentId: string;
  paymentDate: string;
  userId: string;
  userName: string | null;
  userEmail: string | null;
  planName: string | null;
  annual: boolean;
  amount: number;
  refunded: number | null;
  currency: string;
  status: PaymentStatus | string;
  description: string | null;
  receiptNumber: string | null;
  stripeInvoiceId: string | null;
  stripePaymentIntentId: string | null;
  failureReason: string | null;
}

export interface FinanceSubscriptionQuery {
  status?: string;
  planId?: string;
  source?: '' | 'stripe' | 'manual';
  search?: string;
  paidOnly?: boolean | null;
  page?: number;
  pageSize?: number;
}

export interface FinanceSubscriptionItem {
  subscriptionId: string;
  userId: string;
  userName: string | null;
  userEmail: string | null;
  planName: string;
  planPriceMonthly: number;
  annual: boolean;
  status: string;
  isTrial: boolean;
  source: 'stripe' | 'manual';
  monthlyValue: number;
  startDate: string;
  nextRenewalDate: string | null;
  endDate: string | null;
  canceledAt: string | null;
  totalPaid: number;
  stripeSubscriptionId: string | null;
}

// ── Catálogo técnico (componentes y ejercicios del microciclo) ──────────

export interface TechnicalSection {
  code: string;
  defaultName: string;
  name: string;
  isCustom: boolean;
}

export interface TechnicalComponent {
  key: string;
  defaultName: string;
  name: string;
  isCustom: boolean;
  sections: TechnicalSection[];
}

export interface TechnicalNameItem {
  componentKey: string;
  /** Código del ejercicio; vacío o null = el nombre del componente. */
  code?: string | null;
  name?: string | null;
}

export interface SaveTechnicalCatalogResult {
  catalog: TechnicalComponent[];
  changed: number;
  sessionPartsRenamed: number;
  sessionSectionsRenamed: number;
}


// ── Nombres de microciclos base y mesociclos ───────────────────────

export interface PlanningTypeName {
  /** Clave fija del tipo (ordinario, choque, acumulacion…). */
  key: string;
  name: string;
  defaultName: string;
  description?: string | null;
  defaultDescription: string;
  isCustom: boolean;
  /** Solo mesociclos: bloques | clasica. */
  model?: string | null;
}

export interface PlanningNames {
  microcycles: PlanningTypeName[];
  mesocycles: PlanningTypeName[];
}

export type PlanningKind = 'micro' | 'meso';

export interface PlanningTypeNameItem {
  kind: PlanningKind;
  key: string;
  /** Vacío o igual al original = vuelve al original. */
  name?: string | null;
  description?: string | null;
}

export interface SavePlanningNamesResult {
  names: PlanningNames;
  changed: number;
  mesocyclesRenamed: number;
}
