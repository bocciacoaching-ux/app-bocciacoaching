import { Component, ElementRef, computed, effect, inject, signal, viewChild } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { errorMessage } from '../../core/api';
import { AuthService } from '../../core/auth/auth.service';
import { NotifyService } from '../../core/ui/notify.service';
import { label } from '../../core/labels';
import {
  AdminEvaluationItem,
  AdminTeamActivity,
  AppIndicators,
  EVALUATION_KINDS,
  EVALUATION_STATES,
  EvaluationKind,
  EvaluationKindIndicator,
  EvaluationState,
  PagedResult,
  TeamActivitySort,
} from '../../core/models';
import { IndicatorsApi } from '../../core/services/backoffice.api';
import { ApiDatePipe, LabelPipe, RelativeTimePipe } from '../../shared/pipes';
import { queryState } from '../../shared/query-state';
import { BadgeComponent, IconComponent, ModalComponent, PaginationComponent } from '../../shared/ui';
import { GeoFieldsComponent } from '../../shared/geo-fields';

const PAGE_SIZE = 15;
const MONTHS = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];

/** Color de cada tipo de evaluación (mismos de la app: corta, media y larga distancia). */
const KIND_COLOR: Record<EvaluationKind, string> = {
  strength: 'var(--primary)',
  direction: 'var(--teal)',
  saremas: '#6366f1',
};

type Tab = 'evaluaciones' | 'equipos';

@Component({
  selector: 'app-indicators-page',
  imports: [
    FormsModule,
    IconComponent,
    BadgeComponent,
    PaginationComponent,
    ModalComponent,
    ApiDatePipe,
    RelativeTimePipe,
    LabelPipe,
    GeoFieldsComponent,
  ],
  styleUrl: './indicators.page.scss',
  template: `
    <div class="page">
      <div class="page-header">
        <div>
          <h1>Indicadores de la app</h1>
          <p>Uso de Boccia Coaching: evaluaciones, equipos, planificación y bienestar.</p>
        </div>
        <div class="row row-wrap range">
          <label class="field-inline"><span>Desde</span>
            <input type="date" [ngModel]="q.get('from')" (ngModelChange)="q.set({ from: $event })" [max]="q.get('to') || null" />
          </label>
          <label class="field-inline"><span>Hasta</span>
            <input type="date" [ngModel]="q.get('to')" (ngModelChange)="q.set({ to: $event })" [min]="q.get('from') || null" />
          </label>
          @if (q.get('from') || q.get('to')) {
            <button class="btn btn-ghost btn-sm" (click)="q.set({ from: '', to: '' })">Todo el periodo</button>
          }
          <button class="btn btn-ghost" (click)="reload()" [disabled]="loading()">
            <app-icon name="refresh" [size]="16" /> Actualizar
          </button>
        </div>
      </div>

      @if (error()) {
        <div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div>
      }

      @if (data(); as d) {
        <!-- ── KPIs ───────────────────────────────────────────── -->
        <div class="kpis">
          <div class="card kpi">
            <span>Evaluaciones</span><strong>{{ d.totalEvaluations }}</strong>
            <small>{{ d.teamsWithEvaluations }} equipos han evaluado</small>
          </div>
          <button class="card kpi kpi-warning" (click)="filterEvaluations('', 'pending')">
            <span>Pendientes</span><strong>{{ d.pendingEvaluations }}</strong>
            <small>{{ stalePending() }} sin actividad hace más de 7 días</small>
          </button>
          <button class="card kpi kpi-success" (click)="filterEvaluations('', 'completed')">
            <span>Terminadas</span><strong>{{ d.completedEvaluations }}</strong>
            <small>{{ completionRate() }}% de las no canceladas</small>
          </button>
          <button class="card kpi" (click)="filterEvaluations('', 'cancelled')">
            <span>Canceladas</span><strong>{{ d.cancelledEvaluations }}</strong>
            <small>Descartadas por el entrenador</small>
          </button>
          <button class="card kpi" (click)="showTeams()">
            <span>Equipos activos</span><strong>{{ d.activeTeams }}</strong>
            <small>de {{ d.totalTeams }} registrados</small>
          </button>
          <div class="card kpi">
            <span>Entrenadores / atletas</span><strong>{{ d.coaches }} / {{ d.athletes }}</strong>
            <small>Usuarios con cada rol</small>
          </div>
        </div>

        <!-- ── Por tipo de evaluación ─────────────────────────── -->
        <h2 class="group-title">Evaluaciones por tipo</h2>
        <div class="kinds">
          @for (e of d.evaluations; track e.kind) {
            <div class="card kind" [style.--kind]="color(e.kind)">
              <div class="kind-head">
                <span class="kind-dot"></span>
                <h3 class="grow">{{ e.label }}</h3>
                <strong>{{ e.total }}</strong>
              </div>
              <div class="stack-bar" [attr.aria-label]="stackLabel(e)" role="img">
                @for (s of segments(e); track s.state) {
                  @if (s.value > 0) {
                    <span [class]="'seg seg-' + s.state" [style.flex-grow]="s.value" [title]="s.label + ': ' + s.value"></span>
                  }
                } @empty {}
                @if (!e.total) { <span class="seg seg-empty"></span> }
              </div>
              <ul class="kind-states">
                @for (s of segments(e); track s.state) {
                  <li>
                    <button type="button" (click)="filterEvaluations(e.kind, s.state)" [title]="'Ver ' + s.label.toLowerCase()">
                      <span [class]="'legend legend-' + s.state"></span> {{ s.label }} <strong>{{ s.value }}</strong>
                    </button>
                  </li>
                }
              </ul>
              <dl class="kind-facts">
                <div><dt>Tasa de finalización</dt><dd>{{ e.completionRate }}%</dd></div>
                <div><dt>Terminadas (30 días)</dt><dd>{{ e.completedLast30Days }}</dd></div>
                <div><dt>Atletas evaluados</dt><dd>{{ e.athletesEvaluated }}</dd></div>
                <div><dt>Equipos</dt><dd>{{ e.teamsEvaluated }}</dd></div>
              </dl>
              @if (e.stalePending > 0) {
                <button class="stale" (click)="filterStale(e.kind)">
                  <app-icon name="clock" [size]="14" /> {{ e.stalePending }} pendiente{{ e.stalePending === 1 ? '' : 's' }} sin actividad hace más de 7 días
                </button>
              }
            </div>
          }
        </div>

        <!-- ── Evolución mensual + otros módulos ──────────────── -->
        <div class="split">
          <div class="card card-body">
            <div class="row"><h3 class="grow">Evaluaciones creadas por mes</h3><span class="muted small">Últimos 12 meses</span></div>
            <div class="legend-row">
              @for (k of kinds; track k) {
                <span><span class="legend" [style.background]="color(k)"></span> {{ k | label }}</span>
              }
            </div>
            <div class="chart" role="img" aria-label="Evaluaciones creadas por mes">
              @for (m of monthly(); track m.month) {
                <div class="col" [title]="m.tooltip">
                  <div class="col-bars">
                    @for (s of m.parts; track s.kind) {
                      @if (s.value > 0) {
                        <span class="col-seg" [style.height.%]="s.pct * 0.88" [style.background]="color(s.kind)"></span>
                      }
                    }
                    <span class="col-total">{{ m.total || '' }}</span>
                  </div>
                  <span class="col-label">{{ m.label }}</span>
                </div>
              }
            </div>
          </div>

          <div class="side">
            <div class="card card-body">
              <h3>Macrociclos</h3>
              <ul class="bars">
                @for (r of macroRows(); track r.label) {
                  <li><span class="bar-label">{{ r.label }}</span>
                    <span class="bar-track"><span class="bar" [style.width.%]="r.pct" [class.zero]="!r.value"></span></span>
                    <span class="bar-value">{{ r.value }}</span></li>
                }
              </ul>
            </div>
            <div class="card card-body">
              <div class="row"><h3 class="grow">Sesiones de entrenamiento</h3><span class="muted small">Total {{ d.totalTrainingSessions }}</span></div>
              <ul class="bars">
                @for (r of sessionRows(); track r.label) {
                  <li><span class="bar-label">{{ r.label }}</span>
                    <span class="bar-track"><span class="bar" [style.width.%]="r.pct" [class.zero]="!r.value"></span></span>
                    <span class="bar-value">{{ r.value }}</span></li>
                } @empty { <li class="muted small">Sin sesiones registradas</li> }
              </ul>
            </div>
            <div class="card card-body">
              <h3>Bienestar</h3>
              <dl class="kind-facts wellness">
                <div><dt>Cuestionarios</dt><dd>{{ d.wellnessAssessments }}</dd></div>
                <div><dt>Últimos 7 días</dt><dd>{{ d.wellnessLast7Days }}</dd></div>
                <div><dt>Atletas que reportan (30 días)</dt><dd>{{ d.athletesReportingWellness30Days }}</dd></div>
              </dl>
            </div>
          </div>
        </div>
      } @else if (loading()) {
        <div class="loading-row"><span class="spinner"></span> Cargando indicadores…</div>
      }

      <!-- ── Detalle paginado ─────────────────────────────────── -->
      <div class="card" #detail>
        <div class="card-header detail-header">
          <div class="segmented" role="tablist">
            <button role="tab" [class.active]="tab() === 'evaluaciones'" (click)="q.set({ tab: '' })">Evaluaciones</button>
            <button role="tab" [class.active]="tab() === 'equipos'" (click)="q.set({ tab: 'equipos' })">Equipos</button>
          </div>
          <span class="muted small">Paginado en el servidor</span>
        </div>

        @if (tab() === 'evaluaciones') {
          <div class="filters">
            <div class="search">
              <app-icon name="search" [size]="16" />
              <input type="search" placeholder="Buscar por descripción, equipo o entrenador" [ngModel]="search()" (ngModelChange)="onSearch($event)" />
            </div>
            <select [ngModel]="q.get('kind')" (ngModelChange)="q.set({ kind: $event })" aria-label="Tipo">
              <option value="">Todos los tipos</option>
              @for (k of kinds; track k) { <option [value]="k">{{ k | label }}</option> }
            </select>
            <select [ngModel]="q.get('state')" (ngModelChange)="q.set({ state: $event, stale: '' })" aria-label="Estado">
              <option value="">Todos los estados</option>
              @for (s of states; track s) { <option [value]="s">{{ s | label }}</option> }
            </select>
            @if (q.get('teamId')) {
              <span class="team-chip">Equipo: {{ q.get('teamName') || 'seleccionado' }}
                <button type="button" aria-label="Quitar filtro de equipo" (click)="q.set({ teamId: '', teamName: '' })"><app-icon name="x" [size]="14" /></button>
              </span>
            }
            <label class="check"><input type="checkbox" [checked]="q.flag('stale')" (change)="q.set({ stale: !q.flag('stale'), state: '' })" /> Sin actividad (+7 días)</label>
            @if (hasEvalFilters()) {
              <button class="btn btn-ghost btn-sm" (click)="clearEvalFilters()">Limpiar</button>
            }
          </div>

          @if (listError()) {
            <div class="card-body"><div class="alert alert-error"><app-icon name="alert" /> {{ listError() }}</div></div>
          } @else if (evaluations(); as r) {
            @if (r.items.length) {
              <div class="table-wrap" [class.dim]="listLoading()">
                <table class="table">
                  <thead>
                    <tr><th>Evaluación</th><th>Tipo</th><th>Estado</th><th>Equipo</th><th>Entrenador</th><th>Atletas</th><th>Progreso</th><th>Fecha</th><th>Última actividad</th>@if (isAdmin()) { <th class="actions-col"><span class="sr-only">Acciones</span></th> }</tr>
                  </thead>
                  <tbody>
                    @for (e of r.items; track e.kind + e.evaluationId) {
                      <tr>
                        <td class="desc"><div class="cell-title">{{ e.description || 'Sin descripción' }}</div></td>
                        <td><app-badge [value]="e.kind" [text]="e.kindLabel" /></td>
                        <td><app-badge [value]="e.state" /></td>
                        <td>{{ e.teamName || '—' }}</td>
                        <td><div>{{ e.coachName || '—' }}</div><div class="cell-sub">{{ e.coachEmail }}</div></td>
                        <td class="num">{{ e.athletesCount }}</td>
                        <td>
                          <div class="progress" [title]="e.throwsCount + ' de ' + e.expectedThrows + ' lanzamientos'">
                            <span class="progress-track"><span class="progress-bar" [style.width.%]="e.progress" [style.background]="color(e.kind)"></span></span>
                            <span class="small muted nowrap">{{ e.throwsCount }}/{{ e.expectedThrows }}</span>
                          </div>
                        </td>
                        <td class="nowrap">{{ e.evaluationDate | apiDate: 'date' }}</td>
                        <td class="nowrap muted" [title]="(e.updatedAt || e.createdAt) | apiDate">{{ (e.updatedAt || e.createdAt) | relative }}</td>
                        @if (isAdmin()) {
                          <td class="actions-col">
                            <button class="icon-btn danger" type="button" title="Eliminar evaluación" [attr.aria-label]="'Eliminar ' + (e.description || 'evaluación')"
                              (click)="askDelete(e)"><app-icon name="trash" [size]="18" /></button>
                          </td>
                        }
                      </tr>
                    }
                  </tbody>
                </table>
              </div>
              <app-pagination [page]="r.page" [pageSize]="r.pageSize" [totalItems]="r.totalItems" [totalPages]="r.totalPages"
                (pageChange)="q.set({ page: $event }, false)" />
            } @else {
              <div class="empty"><app-icon name="chart" [size]="36" /><strong>No hay evaluaciones con estos filtros</strong></div>
            }
          } @else if (listLoading()) {
            <div class="loading-row"><span class="spinner"></span> Cargando evaluaciones…</div>
          }
        } @else {
          <div class="filters">
            <div class="search">
              <app-icon name="search" [size]="16" />
              <input type="search" placeholder="Buscar por equipo, país o entrenador" [ngModel]="search()" (ngModelChange)="onSearch($event)" />
            </div>
            <select [ngModel]="q.get('sort')" (ngModelChange)="q.set({ sort: $event })" aria-label="Ordenar">
              @for (s of sorts; track s.value) { <option [value]="s.value">{{ s.label }}</option> }
            </select>
            <app-geo-fields mode="filter"
              [value]="{ countryCode: q.get('country') || null, subdivisionCode: q.get('subdivision') || null }"
              (valueChange)="q.set({ country: $event.countryCode ?? '', subdivision: $event.subdivisionCode ?? '' })" />
            <label class="check"><input type="checkbox" [checked]="q.flag('withPending')" (change)="q.set({ withPending: !q.flag('withPending') })" /> Solo con pendientes</label>
          </div>

          @if (listError()) {
            <div class="card-body"><div class="alert alert-error"><app-icon name="alert" /> {{ listError() }}</div></div>
          } @else if (teams(); as r) {
            @if (r.items.length) {
              <div class="table-wrap" [class.dim]="listLoading()">
                <table class="table">
                  <thead>
                    <tr>
                      <th>Equipo</th><th>Entrenador</th><th class="num">Atletas</th>
                      @for (k of kinds; track k) { <th class="num">{{ k | label }}<div class="cell-sub">terminadas / pendientes</div></th> }
                      <th class="num">Total</th><th>Última evaluación</th>
                    </tr>
                  </thead>
                  <tbody>
                    @for (t of r.items; track t.teamId) {
                      <tr class="clickable" (click)="openTeam(t)" title="Ver las evaluaciones de este equipo">
                        <td class="team">
                          <div class="cell-title">{{ t.teamName || 'Sin nombre' }}</div>
                          <div class="cell-sub">{{ t.region ? t.region + ', ' : '' }}{{ t.country || '—' }} @if (!t.active) { · inactivo }</div>
                        </td>
                        <td><div>{{ t.coachName || '—' }}</div><div class="cell-sub">{{ t.coachEmail }}</div></td>
                        <td class="num">{{ t.athletes }}</td>
                        <td class="num">{{ t.strengthCompleted }} / <span [class.pending]="t.strengthPending">{{ t.strengthPending }}</span></td>
                        <td class="num">{{ t.directionCompleted }} / <span [class.pending]="t.directionPending">{{ t.directionPending }}</span></td>
                        <td class="num">{{ t.saremasCompleted }} / <span [class.pending]="t.saremasPending">{{ t.saremasPending }}</span></td>
                        <td class="num"><strong>{{ t.totalEvaluations }}</strong></td>
                        <td class="nowrap muted">{{ t.lastEvaluationAt ? (t.lastEvaluationAt | apiDate: 'date') : 'Nunca' }}</td>
                      </tr>
                    }
                  </tbody>
                </table>
              </div>
              <app-pagination [page]="r.page" [pageSize]="r.pageSize" [totalItems]="r.totalItems" [totalPages]="r.totalPages"
                (pageChange)="q.set({ page: $event }, false)" />
            } @else {
              <div class="empty"><app-icon name="users" [size]="36" /><strong>No hay equipos con estos filtros</strong></div>
            }
          } @else if (listLoading()) {
            <div class="loading-row"><span class="spinner"></span> Cargando equipos…</div>
          }
        }
      </div>
    </div>

    @if (toDelete(); as e) {
      <app-modal title="Eliminar evaluación" (closed)="closeDelete()">
        <div class="stack delete-modal">
          <div class="alert alert-error"><app-icon name="alert" />
            <span>Esta acción no se puede deshacer. Se borrarán la evaluación, sus <strong>{{ e.throwsCount }} lanzamientos</strong>,
            los atletas inscritos y sus estadísticas. Úsala solo para pruebas registradas por error.</span>
          </div>
          <dl class="kv-list">
            <div><dt>Prueba</dt><dd><app-badge [value]="e.kind" [text]="e.kindLabel" /></dd></div>
            <div><dt>Evaluación</dt><dd>{{ e.description || 'Sin descripción' }}</dd></div>
            <div><dt>Estado</dt><dd><app-badge [value]="e.state" /></dd></div>
            <div><dt>Equipo</dt><dd>{{ e.teamName || '—' }}</dd></div>
            <div><dt>Entrenador</dt><dd>{{ e.coachName || '—' }}</dd></div>
            <div><dt>Fecha</dt><dd>{{ e.evaluationDate | apiDate: 'date' }}</dd></div>
            <div><dt>Atletas / lanzamientos</dt><dd>{{ e.athletesCount }} / {{ e.throwsCount }} de {{ e.expectedThrows }}</dd></div>
          </dl>
          @if (e.state === 'completed') {
            <p class="hint warn"><app-icon name="alert" [size]="14" /> Está terminada: sus resultados dejarán de aparecer en las estadísticas de los atletas y del equipo.</p>
          }
          @if (e.state === 'pending') {
            <p class="hint">Si el entrenador la tiene abierta en la app, al continuar verá que ya no existe y podrá iniciar una nueva.</p>
          }
          <label class="field">
            <span>Motivo de la eliminación *</span>
            <textarea rows="3" maxlength="500" [ngModel]="deleteReason()" (ngModelChange)="deleteReason.set($event)"
              placeholder="Ej.: se registró con el equipo equivocado"></textarea>
          </label>
          <label class="field">
            <span>Escribe <strong>ELIMINAR</strong> para confirmar</span>
            <input type="text" autocomplete="off" [ngModel]="deleteConfirm()" (ngModelChange)="deleteConfirm.set($event)" />
          </label>
          @if (deleteError()) {
            <div class="alert alert-error"><app-icon name="alert" /> {{ deleteError() }}</div>
          }
        </div>
        <ng-container modal-actions>
          <button class="btn btn-ghost" type="button" (click)="closeDelete()" [disabled]="deleting()">Cancelar</button>
          <button class="btn btn-danger" type="button" (click)="confirmDelete()" [disabled]="!canDelete() || deleting()">
            @if (deleting()) { <span class="spinner"></span> } <app-icon name="trash" [size]="16" /> Eliminar evaluación
          </button>
        </ng-container>
      </app-modal>
    }
  `,
})
export class IndicatorsPage {
  private readonly api = inject(IndicatorsApi);
  private readonly notify = inject(NotifyService);
  protected readonly isAdmin = inject(AuthService).isAdmin;

  // Eliminar evaluación (solo Admin)
  protected readonly toDelete = signal<AdminEvaluationItem | null>(null);
  protected readonly deleteReason = signal('');
  protected readonly deleteConfirm = signal('');
  protected readonly deleting = signal(false);
  protected readonly deleteError = signal<string | null>(null);
  protected readonly canDelete = computed(
    () => this.deleteReason().trim().length >= 5 && this.deleteConfirm().trim().toUpperCase() === 'ELIMINAR',
  );
  protected readonly q = queryState();
  private readonly detail = viewChild<ElementRef<HTMLElement>>('detail');

  protected readonly kinds = EVALUATION_KINDS;
  protected readonly states = EVALUATION_STATES;
  protected readonly sorts: { value: TeamActivitySort | ''; label: string }[] = [
    { value: '', label: 'Más evaluaciones' },
    { value: 'pending', label: 'Más pendientes' },
    { value: 'athletes', label: 'Más atletas' },
    { value: 'recent', label: 'Más recientes' },
    { value: 'name', label: 'Nombre (A-Z)' },
  ];

  protected readonly data = signal<AppIndicators | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);

  protected readonly evaluations = signal<PagedResult<AdminEvaluationItem> | null>(null);
  protected readonly teams = signal<PagedResult<AdminTeamActivity> | null>(null);
  protected readonly listLoading = signal(false);
  protected readonly listError = signal<string | null>(null);

  protected readonly tab = computed<Tab>(() => (this.q.get('tab') === 'equipos' ? 'equipos' : 'evaluaciones'));
  protected readonly search = signal(this.q.get('search'));
  private searchTimer?: ReturnType<typeof setTimeout>;
  private readonly tick = signal(0);

  protected readonly hasEvalFilters = computed(() =>
    ['kind', 'state', 'search', 'stale', 'teamId'].some((k) => !!this.q.params()[k]),
  );

  protected readonly stalePending = computed(() => this.data()?.evaluations.reduce((s, e) => s + e.stalePending, 0) ?? 0);
  protected readonly completionRate = computed(() => {
    const d = this.data();
    if (!d) return 0;
    const base = d.totalEvaluations - d.cancelledEvaluations;
    return base > 0 ? Math.round((d.completedEvaluations * 1000) / base) / 10 : 0;
  });

  protected readonly monthly = computed(() => {
    const list = this.data()?.monthly ?? [];
    const max = Math.max(1, ...list.map((m) => m.strength + m.direction + m.saremas));
    return list.map((m) => {
      const [y, mo] = m.month.split('-').map(Number);
      const total = m.strength + m.direction + m.saremas;
      const parts = (['strength', 'direction', 'saremas'] as EvaluationKind[]).map((kind) => ({
        kind,
        value: m[kind],
        pct: (m[kind] / max) * 100,
      }));
      return {
        month: m.month,
        label: `${MONTHS[(mo || 1) - 1]} ${String(y).slice(2)}`,
        total,
        parts,
        tooltip: `${MONTHS[(mo || 1) - 1]} ${y}: ${total} evaluaciones (fuerza ${m.strength}, dirección ${m.direction}, SAREMAS+ ${m.saremas}; ${m.completed} terminadas)`,
      };
    });
  });

  protected readonly macroRows = computed(() => {
    const d = this.data();
    if (!d) return [];
    return rows([
      ['En curso', d.activeMacrocycles],
      ['Próximos', d.upcomingMacrocycles],
      ['Finalizados', d.finishedMacrocycles],
    ]);
  });

  protected readonly sessionRows = computed(() => {
    const d = this.data();
    if (!d) return [];
    const order = ['programada', 'en_proceso', 'terminada', 'finalizada', 'cancelada'];
    const entries = Object.entries(d.trainingSessionsByStatus ?? {}).sort(
      (a, b) => (order.indexOf(a[0]) + 1 || 99) - (order.indexOf(b[0]) + 1 || 99),
    );
    return rows(entries.map(([k, v]) => [label(k), v]));
  });

  constructor() {
    // Resumen: depende solo del rango de fechas.
    effect(() => {
      this.tick();
      this.loadSummary(this.q.get('from'), this.q.get('to'));
    });

    // Listado paginado: depende de la pestaña y de sus filtros en la URL.
    effect(() => {
      this.tick();
      const tab = this.tab();
      const page = this.q.page();
      const search = this.q.get('search');
      if (tab === 'evaluaciones') {
        const stale = this.q.flag('stale');
        this.loadEvaluations({
          kind: this.q.get('kind') as EvaluationKind | '',
          state: this.q.get('state') as EvaluationState | '',
          search,
          teamId: this.q.get('teamId') || undefined,
          stale: stale ? true : null,
          from: this.q.get('from') || undefined,
          to: this.q.get('to') || undefined,
          page,
          pageSize: PAGE_SIZE,
        });
      } else {
        this.loadTeams({
          search,
          sort: this.q.get('sort') as TeamActivitySort | '',
          withPending: this.q.flag('withPending') ? true : null,
          countryCode: this.q.get('country') || undefined,
          subdivisionCode: this.q.get('subdivision') || undefined,
          page,
          pageSize: PAGE_SIZE,
        });
      }
    });
  }

  reload(): void {
    this.tick.update((n) => n + 1);
  }

  private loadSummary(from: string, to: string): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.summary({ from: from || undefined, to: to || undefined }).subscribe({
      next: (d) => {
        this.data.set(d);
        this.loading.set(false);
      },
      error: (err) => {
        this.error.set(errorMessage(err));
        this.loading.set(false);
      },
    });
  }

  private loadEvaluations(query: Parameters<IndicatorsApi['evaluations']>[0]): void {
    this.listLoading.set(true);
    this.listError.set(null);
    this.teams.set(null);
    this.api.evaluations(query).subscribe({
      next: (r) => {
        this.evaluations.set(r);
        this.listLoading.set(false);
      },
      error: (err) => {
        this.listError.set(errorMessage(err));
        this.listLoading.set(false);
      },
    });
  }

  private loadTeams(query: Parameters<IndicatorsApi['teams']>[0]): void {
    this.listLoading.set(true);
    this.listError.set(null);
    this.evaluations.set(null);
    this.api.teams(query).subscribe({
      next: (r) => {
        this.teams.set(r);
        this.listLoading.set(false);
      },
      error: (err) => {
        this.listError.set(errorMessage(err));
        this.listLoading.set(false);
      },
    });
  }

  onSearch(value: string): void {
    this.search.set(value);
    clearTimeout(this.searchTimer);
    this.searchTimer = setTimeout(() => this.q.set({ search: value.trim() }), 350);
  }

  filterEvaluations(kind: EvaluationKind | '', state: EvaluationState | ''): void {
    this.search.set('');
    this.q.set({ tab: '', kind, state, stale: '', search: '', teamId: '', teamName: '', sort: '', withPending: '' });
    this.scrollToDetail();
  }

  filterStale(kind: EvaluationKind): void {
    this.search.set('');
    this.q.set({ tab: '', kind, state: '', stale: true, search: '', teamId: '', teamName: '', sort: '', withPending: '' });
    this.scrollToDetail();
  }

  showTeams(): void {
    this.search.set('');
    this.q.set({ tab: 'equipos', kind: '', state: '', stale: '', search: '', teamId: '', teamName: '' });
    this.scrollToDetail();
  }

  openTeam(t: AdminTeamActivity): void {
    this.search.set('');
    this.q.set({ tab: '', teamId: t.teamId, teamName: t.teamName ?? '', search: '', kind: '', state: '', stale: '', sort: '', withPending: '' });
    this.scrollToDetail();
  }

  clearEvalFilters(): void {
    this.search.set('');
    this.q.set({ kind: '', state: '', search: '', stale: '', teamId: '', teamName: '' });
  }

  askDelete(e: AdminEvaluationItem): void {
    this.deleteReason.set('');
    this.deleteConfirm.set('');
    this.deleteError.set(null);
    this.toDelete.set(e);
  }

  closeDelete(): void {
    if (this.deleting()) return;
    this.toDelete.set(null);
  }

  confirmDelete(): void {
    const e = this.toDelete();
    if (!e || !this.canDelete()) return;
    this.deleting.set(true);
    this.deleteError.set(null);
    this.api.deleteEvaluation(e.kind, e.evaluationId, this.deleteReason().trim()).subscribe({
      next: ({ data, message }) => {
        this.deleting.set(false);
        this.toDelete.set(null);
        this.notify.success(`${message} (${data.throwsDeleted} lanzamientos borrados)`);
        // Si era el último de la página, volver a la anterior.
        const r = this.evaluations();
        if (r && r.items.length === 1 && r.page > 1) this.q.set({ page: r.page - 1 }, false);
        this.reload();
      },
      error: (err) => {
        this.deleting.set(false);
        this.deleteError.set(errorMessage(err));
      },
    });
  }

  protected color(kind: EvaluationKind): string {
    return KIND_COLOR[kind] ?? 'var(--primary)';
  }

  protected segments(e: EvaluationKindIndicator): { state: EvaluationState; label: string; value: number }[] {
    return [
      { state: 'completed', label: 'Terminadas', value: e.completed },
      { state: 'pending', label: 'Pendientes', value: e.pending },
      { state: 'cancelled', label: 'Canceladas', value: e.cancelled },
    ];
  }

  protected stackLabel(e: EvaluationKindIndicator): string {
    return `${e.label}: ${e.completed} terminadas, ${e.pending} pendientes, ${e.cancelled} canceladas`;
  }

  private scrollToDetail(): void {
    setTimeout(() => this.detail()?.nativeElement.scrollIntoView({ behavior: 'smooth', block: 'start' }), 50);
  }
}

function rows(entries: [string, number][]): { label: string; value: number; pct: number }[] {
  const max = Math.max(1, ...entries.map(([, v]) => v));
  return entries.map(([l, value]) => ({ label: l, value, pct: (value / max) * 100 }));
}
