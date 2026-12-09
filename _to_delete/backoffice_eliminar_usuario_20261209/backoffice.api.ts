import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, forkJoin, map, of, catchError, shareReplay, tap } from 'rxjs';

type Cached<T> = (() => Observable<T>) & { invalidate: () => void };

/**
 * Caché en memoria para catálogos que casi no cambian: se comparte entre pantallas y caduca a los [ttlMs].
 * Si la petición falla, no se guarda el error: el siguiente llamado vuelve a intentarlo.
 */
function cached<T>(factory: () => Observable<T>, ttlMs: number): Cached<T> {
  let value$: Observable<T> | undefined;
  let expires = 0;
  const get = () => {
    if (!value$ || Date.now() > expires) {
      expires = Date.now() + ttlMs;
      value$ = factory().pipe(
        catchError((err) => {
          value$ = undefined;
          throw err;
        }),
        shareReplay({ bufferSize: 1, refCount: false }),
      );
    }
    return value$;
  };
  return Object.assign(get, { invalidate: () => (value$ = undefined) });
}
import { API, toParams, unwrap, unwrapWithMessage } from '../api';
import {
  AdminAssignPlan,
  FinancePaymentItem,
  FinancePaymentQuery,
  FinanceSubscriptionItem,
  FinanceSubscriptionQuery,
  FinanceSummary,
  StripeStatus,
  StripeSyncResult,
  AdminEvaluationDeleted,
  EvaluationKind,
  AdminEvaluationItem,
  AdminEvaluationQuery,
  AdminTeamActivity,
  AdminTeamActivityQuery,
  AppIndicators,
  IndicatorsRange,
  AdminCreateUser,
  AdminCreatedUser,
  AdminTemporaryPassword,
  AdminUpdateUser,
  AdminUserDetail,
  AdminUserListItem,
  AdminUserQuery,
  AdminUserSubscription,
  ApiResponse,
  BackOfficeDashboard,
  FeatureDefinition,
  PagedResult,
  PqrsDetail,
  PqrsListItem,
  PqrsQuery,
  PqrsStatus,
  RoleName,
  StaffMember,
  SubscriptionType,
  SubscriptionTypeInput,
  TicketAttachmentUpload,
  TicketDetail,
  TicketListItem,
  TicketPriority,
  TicketQuery,
  TicketStatus,
  SaveTechnicalCatalogResult,
  TechnicalComponent,
  TechnicalNameItem,
  PlanningKind,
  PlanningNames,
  PlanningTypeNameItem,
  SavePlanningNamesResult,
} from '../models';

/** GET /api/v1/admin/dashboard — Admin y Support. */
@Injectable({ providedIn: 'root' })
export class DashboardApi {
  private readonly http = inject(HttpClient);
  get(): Observable<BackOfficeDashboard> {
    return this.http.get<ApiResponse<BackOfficeDashboard>>(`${API}/v1/admin/dashboard`).pipe(unwrap());
  }
}

/** /api/v1/admin/users — solo Admin. */
@Injectable({ providedIn: 'root' })
export class AdminUsersApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/v1/admin/users`;

  search(query: AdminUserQuery): Observable<PagedResult<AdminUserListItem>> {
    return this.http
      .get<ApiResponse<PagedResult<AdminUserListItem>>>(this.base, { params: toParams(query) })
      .pipe(unwrap());
  }
  get(userId: string): Observable<AdminUserDetail> {
    return this.http.get<ApiResponse<AdminUserDetail>>(`${this.base}/${userId}`).pipe(unwrap());
  }
  create(body: AdminCreateUser): Observable<AdminCreatedUser> {
    return this.http.post<ApiResponse<AdminCreatedUser>>(this.base, body).pipe(unwrap());
  }
  update(userId: string, body: AdminUpdateUser): Observable<AdminUserDetail> {
    return this.http.put<ApiResponse<AdminUserDetail>>(`${this.base}/${userId}`, body).pipe(unwrap());
  }
  setStatus(userId: string, active: boolean, reason?: string): Observable<AdminUserDetail> {
    return this.http
      .put<ApiResponse<AdminUserDetail>>(`${this.base}/${userId}/status`, { active, reason: reason || null })
      .pipe(unwrap());
  }
  setRoles(userId: string, roles: RoleName[]): Observable<AdminUserDetail> {
    return this.http.put<ApiResponse<AdminUserDetail>>(`${this.base}/${userId}/roles`, { roles }).pipe(unwrap());
  }
  sendResetCode(userId: string): Observable<string> {
    return this.http
      .post<ApiResponse<boolean>>(`${this.base}/${userId}/password-reset/send-code`, {})
      .pipe(unwrapWithMessage(), map((r) => r.message));
  }
  temporaryPassword(userId: string): Observable<AdminTemporaryPassword> {
    return this.http
      .post<ApiResponse<AdminTemporaryPassword>>(`${this.base}/${userId}/password-reset/temporary`, {})
      .pipe(unwrap());
  }
  revokeSessions(userId: string): Observable<string> {
    return this.http
      .post<ApiResponse<boolean>>(`${this.base}/${userId}/revoke-sessions`, {})
      .pipe(unwrapWithMessage(), map((r) => r.message));
  }

  // ── Plan de suscripción (asignación manual, sin Stripe) ──
  getSubscription(userId: string): Observable<AdminUserSubscription> {
    return this.http.get<ApiResponse<AdminUserSubscription>>(`${this.base}/${userId}/subscription`).pipe(unwrap());
  }
  assignPlan(userId: string, body: AdminAssignPlan): Observable<AdminUserSubscription> {
    return this.http.put<ApiResponse<AdminUserSubscription>>(`${this.base}/${userId}/subscription`, body).pipe(unwrap());
  }
  removePlan(userId: string): Observable<AdminUserSubscription> {
    return this.http.delete<ApiResponse<AdminUserSubscription>>(`${this.base}/${userId}/subscription`).pipe(unwrap());
  }

  /** Admin + Support activos, para asignar casos. En caché 5 minutos (se pide en cada caso abierto). */
  readonly staff = cached(() => this.loadStaff(), 5 * 60_000);

  private loadStaff(): Observable<StaffMember[]> {
    const byRole = (role: RoleName) =>
      this.search({ role, active: true, pageSize: 100 }).pipe(
        map((r) => r.items),
        catchError(() => of([] as AdminUserListItem[])),
      );
    return forkJoin([byRole('Admin'), byRole('Support')]).pipe(
      map(([admins, support]) => {
        const seen = new Map<string, StaffMember>();
        for (const u of [...admins, ...support]) {
          const name = [u.firstName, u.lastName].filter(Boolean).join(' ') || u.email || u.userId;
          seen.set(u.userId, { userId: u.userId, name });
        }
        return [...seen.values()].sort((a, b) => a.name.localeCompare(b.name, 'es'));
      }),
    );
  }
}

/** /api/v1/admin/pqrs — Admin y Support. */
@Injectable({ providedIn: 'root' })
export class PqrsApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/v1/admin/pqrs`;

  search(query: PqrsQuery): Observable<PagedResult<PqrsListItem>> {
    return this.http.get<ApiResponse<PagedResult<PqrsListItem>>>(this.base, { params: toParams(query) }).pipe(unwrap());
  }
  get(id: string): Observable<PqrsDetail> {
    return this.http.get<ApiResponse<PqrsDetail>>(`${this.base}/${id}`).pipe(unwrap());
  }
  assign(id: string, assignedToId: string | null): Observable<PqrsDetail> {
    return this.http.put<ApiResponse<PqrsDetail>>(`${this.base}/${id}/assign`, { assignedToId }).pipe(unwrap());
  }
  changeStatus(id: string, status: PqrsStatus, message?: string): Observable<PqrsDetail> {
    return this.http
      .put<ApiResponse<PqrsDetail>>(`${this.base}/${id}/status`, { status, message: message || null })
      .pipe(unwrap());
  }
  respond(id: string, response: string): Observable<PqrsDetail> {
    return this.http.post<ApiResponse<PqrsDetail>>(`${this.base}/${id}/respond`, { response }).pipe(unwrap());
  }
  comment(id: string, message: string, isInternal: boolean): Observable<PqrsDetail> {
    return this.http
      .post<ApiResponse<PqrsDetail>>(`${this.base}/${id}/comments`, { message, isInternal })
      .pipe(unwrap());
  }
}

/** /api/v1/admin/tickets — Admin y Support. */
@Injectable({ providedIn: 'root' })
export class TicketsApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/v1/admin/tickets`;

  search(query: TicketQuery): Observable<PagedResult<TicketListItem>> {
    return this.http
      .get<ApiResponse<PagedResult<TicketListItem>>>(this.base, { params: toParams(query) })
      .pipe(unwrap());
  }
  get(id: string): Observable<TicketDetail> {
    return this.http.get<ApiResponse<TicketDetail>>(`${this.base}/${id}`).pipe(unwrap());
  }
  assign(id: string, assignedToId: string | null): Observable<TicketDetail> {
    return this.http.put<ApiResponse<TicketDetail>>(`${this.base}/${id}/assign`, { assignedToId }).pipe(unwrap());
  }
  changeStatus(id: string, status: TicketStatus, message?: string): Observable<TicketDetail> {
    return this.http
      .put<ApiResponse<TicketDetail>>(`${this.base}/${id}/status`, { status, message: message || null })
      .pipe(unwrap());
  }
  changePriority(id: string, priority: TicketPriority): Observable<TicketDetail> {
    return this.http.put<ApiResponse<TicketDetail>>(`${this.base}/${id}/priority`, { priority }).pipe(unwrap());
  }
  reply(
    id: string,
    message: string,
    isInternal: boolean,
    status?: TicketStatus | null,
    attachments: TicketAttachmentUpload[] = [],
  ): Observable<TicketDetail> {
    return this.http
      .post<ApiResponse<TicketDetail>>(`${this.base}/${id}/messages`, {
        message,
        isInternal,
        status: status || null,
        attachments: attachments.length ? attachments : null,
      })
      .pipe(unwrap());
  }
  /** Imagen adjunta (se pide con el token, por eso no sirve un <img src> directo). */
  attachment(ticketId: string, attachmentId: string): Observable<Blob> {
    return this.http.get(`${this.base}/${ticketId}/attachments/${attachmentId}`, { responseType: 'blob' });
  }
}

/** GET /api/v1/features/catalog — funcionalidades por rol que se habilitan por plan. */
@Injectable({ providedIn: 'root' })
export class FeaturesApi {
  private readonly http = inject(HttpClient);
  /** El catálogo solo cambia al desplegar la API: en caché 10 minutos. */
  readonly catalog = cached(
    () => this.http.get<ApiResponse<FeatureDefinition[]>>(`${API}/v1/features/catalog`).pipe(unwrap()),
    10 * 60_000,
  );
}

/**
 * Planes: /api/Subscription/types (ruta legacy: siempre HTTP 200, el error viene en success:false).
 * Lectura pública; crear, editar y eliminar exigen rol Admin.
 */
@Injectable({ providedIn: 'root' })
export class PlansApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/Subscription/types`;

  /** En caché 5 minutos (filtro de usuarios, tarjeta de plan). [fresh] = pedir de nuevo (pantalla Planes). */
  private readonly cachedList = cached(
    () => this.http.get<ApiResponse<SubscriptionType[]>>(this.base).pipe(unwrap(), map((r) => r ?? [])),
    5 * 60_000,
  );

  list(fresh = false): Observable<SubscriptionType[]> {
    if (fresh) this.cachedList.invalidate();
    return this.cachedList();
  }
  create(body: SubscriptionTypeInput): Observable<SubscriptionType> {
    return this.http.post<ApiResponse<SubscriptionType>>(this.base, body).pipe(unwrap(), tap(() => this.cachedList.invalidate()));
  }
  update(id: string, body: SubscriptionTypeInput): Observable<SubscriptionType> {
    return this.http
      .put<ApiResponse<SubscriptionType>>(`${this.base}/${id}`, body)
      .pipe(unwrap(), tap(() => this.cachedList.invalidate()));
  }
  delete(id: string): Observable<boolean> {
    return this.http.delete<ApiResponse<boolean>>(`${this.base}/${id}`).pipe(unwrap(), tap(() => this.cachedList.invalidate()));
  }
}

/** /api/v1/admin/indicators — indicadores de uso de la app (Admin y Support). */
@Injectable({ providedIn: 'root' })
export class IndicatorsApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/v1/admin/indicators`;

  summary(range: IndicatorsRange = {}): Observable<AppIndicators> {
    return this.http.get<ApiResponse<AppIndicators>>(this.base, { params: toParams(range) }).pipe(unwrap());
  }
  evaluations(query: AdminEvaluationQuery): Observable<PagedResult<AdminEvaluationItem>> {
    return this.http
      .get<ApiResponse<PagedResult<AdminEvaluationItem>>>(`${this.base}/evaluations`, { params: toParams(query) })
      .pipe(unwrap());
  }
  /** Solo Admin. Borra la evaluación con sus lanzamientos, atletas inscritos y estadísticas. */
  deleteEvaluation(kind: EvaluationKind, evaluationId: string, reason: string): Observable<{ data: AdminEvaluationDeleted; message: string }> {
    return this.http
      .delete<ApiResponse<AdminEvaluationDeleted>>(`${this.base}/evaluations/${kind}/${evaluationId}`, {
        params: toParams({ reason }),
      })
      .pipe(unwrapWithMessage());
  }
  teams(query: AdminTeamActivityQuery): Observable<PagedResult<AdminTeamActivity>> {
    return this.http
      .get<ApiResponse<PagedResult<AdminTeamActivity>>>(`${this.base}/teams`, { params: toParams(query) })
      .pipe(unwrap());
  }
}

/** /api/v1/admin/finance — finanzas y Stripe (solo Admin). */
@Injectable({ providedIn: 'root' })
export class FinanceApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/v1/admin/finance`;

  summary(range: IndicatorsRange = {}): Observable<FinanceSummary> {
    return this.http.get<ApiResponse<FinanceSummary>>(`${this.base}/summary`, { params: toParams(range) }).pipe(unwrap());
  }
  payments(query: FinancePaymentQuery): Observable<PagedResult<FinancePaymentItem>> {
    return this.http
      .get<ApiResponse<PagedResult<FinancePaymentItem>>>(`${this.base}/payments`, { params: toParams(query) })
      .pipe(unwrap());
  }
  subscriptions(query: FinanceSubscriptionQuery): Observable<PagedResult<FinanceSubscriptionItem>> {
    return this.http
      .get<ApiResponse<PagedResult<FinanceSubscriptionItem>>>(`${this.base}/subscriptions`, { params: toParams(query) })
      .pipe(unwrap());
  }
  stripeStatus(): Observable<StripeStatus> {
    return this.http.get<ApiResponse<StripeStatus>>(`${this.base}/stripe/status`).pipe(unwrap());
  }
  syncPlans(): Observable<{ data: StripeSyncResult; message: string }> {
    return this.http.post<ApiResponse<StripeSyncResult>>(`${this.base}/stripe/sync-plans`, {}).pipe(unwrapWithMessage());
  }
}

/** /api/v1/admin/technical-catalog — nombres de componentes técnicos y ejercicios (solo Admin). */
@Injectable({ providedIn: 'root' })
export class TechnicalCatalogApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/v1/admin/technical-catalog`;

  list(): Observable<TechnicalComponent[]> {
    return this.http.get<ApiResponse<TechnicalComponent[]>>(this.base).pipe(unwrap(), map((r) => r ?? []));
  }
  save(items: TechnicalNameItem[], applyToScheduledSessions: boolean): Observable<{ data: SaveTechnicalCatalogResult; message: string }> {
    return this.http
      .put<ApiResponse<SaveTechnicalCatalogResult>>(this.base, { items, applyToScheduledSessions })
      .pipe(unwrapWithMessage());
  }
  reset(): Observable<TechnicalComponent[]> {
    return this.http.delete<ApiResponse<TechnicalComponent[]>>(this.base).pipe(unwrap(), map((r) => r ?? []));
  }
}


/** /api/v1/admin/planning-names — nombres de microciclos base y mesociclos (solo Admin). */
@Injectable({ providedIn: 'root' })
export class PlanningNamesApi {
  private readonly http = inject(HttpClient);
  private readonly base = `${API}/v1/admin/planning-names`;

  get(): Observable<PlanningNames> {
    return this.http.get<ApiResponse<PlanningNames>>(this.base).pipe(unwrap());
  }
  save(items: PlanningTypeNameItem[], applyToExisting: boolean): Observable<{ data: SavePlanningNamesResult; message: string }> {
    return this.http
      .put<ApiResponse<SavePlanningNamesResult>>(this.base, { items, applyToExisting })
      .pipe(unwrapWithMessage());
  }
  reset(kind?: PlanningKind, key?: string): Observable<PlanningNames> {
    const params: Record<string, string> = {};
    if (kind) params['kind'] = kind;
    if (key) params['key'] = key;
    return this.http.delete<ApiResponse<PlanningNames>>(this.base, { params }).pipe(unwrap());
  }
}
