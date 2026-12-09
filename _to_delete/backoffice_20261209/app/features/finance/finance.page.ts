import { Component, ElementRef, computed, effect, inject, signal, viewChild } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { errorMessage } from '../../core/api';
import {
  FinancePaymentItem,
  FinanceSubscriptionItem,
  FinanceSummary,
  PagedResult,
  StripeStatus,
} from '../../core/models';
import { FinanceApi } from '../../core/services/backoffice.api';
import { NotifyService } from '../../core/ui/notify.service';
import { ApiDatePipe, LabelPipe } from '../../shared/pipes';
import { queryState } from '../../shared/query-state';
import { BadgeComponent, IconComponent, PaginationComponent } from '../../shared/ui';

const PAGE_SIZE = 15;
const MONTHS = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
const PAYMENT_STATUSES = ['succeeded', 'failed', 'pending', 'refunded', 'canceled'];
const SUB_STATUSES = ['active', 'past_due', 'trial', 'canceled', 'incomplete', 'unpaid'];

type Tab = 'pagos' | 'suscripciones';

function isoDate(d: Date): string {
  const p = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

@Component({
  selector: 'app-finance-page',
  imports: [FormsModule, IconComponent, BadgeComponent, PaginationComponent, ApiDatePipe, LabelPipe],
  styleUrl: './finance.page.scss',
  template: `
    <div class="page">
      <div class="page-header">
        <div>
          <h1>Finanzas</h1>
          <p>Ingresos de la aplicación, suscripciones de pago y estado de Stripe.</p>
        </div>
        <div class="row row-wrap range">
          <div class="segmented presets" role="group" aria-label="Periodo">
            @for (p of presets; track p.key) {
              <button type="button" [class.active]="activePreset() === p.key" (click)="applyPreset(p.key)">{{ p.label }}</button>
            }
          </div>
          <label class="field-inline"><span>Desde</span>
            <input type="date" [ngModel]="from()" (ngModelChange)="q.set({ from: $event })" [max]="to()" />
          </label>
          <label class="field-inline"><span>Hasta</span>
            <input type="date" [ngModel]="to()" (ngModelChange)="q.set({ to: $event })" [min]="from()" />
          </label>
          <button class="btn btn-ghost" (click)="reload()" [disabled]="loading()"><app-icon name="refresh" [size]="16" /> Actualizar</button>
        </div>
      </div>

      <!-- ── Estado de Stripe ─────────────────────────────────── -->
      @if (stripe(); as st) {
        <div class="card stripe" [class.ok]="st.configured && !st.pendingSteps.length">
          <div class="stripe-head">
            <span class="stripe-logo">stripe</span>
            <div class="grow">
              <strong>
                @if (!st.configured) { Pasarela de pago sin configurar }
                @else if (st.pendingSteps.length) { Stripe conectado con pasos pendientes }
                @else { Stripe conectado }
              </strong>
              <div class="muted small">
                Moneda {{ st.currency }} · Planes de pago sincronizados {{ st.plansSynced }}/{{ st.plansTotal }} · Webhook <code>{{ st.webhookPath }}</code>
              </div>
            </div>
            @if (st.configured) {
              <app-badge [value]="st.liveMode ? 'live' : 'test'" [text]="st.liveMode ? 'Producción' : 'Modo prueba'" [tone]="st.liveMode ? 'success' : 'warning'" />
            }
            <button class="btn btn-secondary btn-sm" (click)="syncPlans()" [disabled]="!st.configured || syncing()">
              @if (syncing()) { <span class="spinner"></span> } <app-icon name="refresh" [size]="14" /> Sincronizar planes con Stripe
            </button>
          </div>
          @if (st.pendingSteps.length) {
            <ol class="steps">
              @for (s of st.pendingSteps; track s) { <li>{{ s }}</li> }
            </ol>
          }
        </div>
      }

      @if (error()) {
        <div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div>
      }

      @if (data(); as d) {
        <!-- ── KPIs ─────────────────────────────────────────── -->
        <div class="kpis">
          <div class="card kpi kpi-main">
            <span>Ingresos netos del periodo</span>
            <strong>{{ money(d.netRevenue) }}</strong>
            <small>
              @if (d.netRevenueGrowth !== null) {
                <span [class.up]="d.netRevenueGrowth >= 0" [class.down]="d.netRevenueGrowth < 0">
                  {{ d.netRevenueGrowth >= 0 ? '▲' : '▼' }} {{ abs(d.netRevenueGrowth) }}%
                </span> vs. periodo anterior ({{ money(d.previousNetRevenue) }})
              } @else { Bruto {{ money(d.grossRevenue) }} · reembolsos {{ money(d.refunds) }} }
            </small>
          </div>
          <div class="card kpi">
            <span>MRR (ingreso recurrente mensual)</span>
            <strong>{{ money(d.mrr) }}</strong>
            <small>ARR {{ money(d.arr) }}</small>
          </div>
          <div class="card kpi">
            <span>Suscripciones de pago</span>
            <strong>{{ d.payingSubscriptions }}</strong>
            <small>Ingreso promedio por usuario {{ money(d.arpu) }}/mes</small>
          </div>
          <div class="card kpi">
            <span>Nuevas / canceladas</span>
            <strong><span class="up">+{{ d.newPaidSubscriptions }}</span> / <span class="down">−{{ d.canceledPaidSubscriptions }}</span></strong>
            <small>Tasa de cancelación {{ d.churnRate }}%</small>
          </div>
          <button class="card kpi" (click)="showPayments('failed')">
            <span>Pagos fallidos</span>
            <strong [class.down]="d.failedPayments > 0">{{ d.failedPayments }}</strong>
            <small>{{ money(d.failedAmount) }} sin cobrar · {{ d.pastDueSubscriptions }} en mora</small>
          </button>
          <button class="card kpi" (click)="showSubscriptions('manual')">
            <span>Planes de pago asignados a mano</span>
            <strong>{{ d.manualPaidSubscriptions }}</strong>
            <small>Equivalen a {{ money(d.manualPotentialMrr) }}/mes sin cobrar</small>
          </button>
        </div>

        <div class="split">
          <!-- ── Ingresos por mes ───────────────────────────── -->
          <div class="card card-body">
            <div class="row"><h3 class="grow">Ingresos netos por mes</h3><span class="muted small">Últimos 12 meses · {{ d.currency }}</span></div>
            @if (hasMonthlyRevenue()) {
              <div class="chart" role="img" aria-label="Ingresos netos por mes">
                @for (m of monthly(); track m.month) {
                  <div class="col" [title]="m.tooltip">
                    <div class="col-bars">
                      <span class="col-seg" [style.height.%]="m.pct"></span>
                      <span class="col-total">{{ m.short }}</span>
                    </div>
                    <span class="col-label">{{ m.label }}</span>
                  </div>
                }
              </div>
            } @else {
              <div class="empty small-empty"><app-icon name="wallet" [size]="32" />
                <strong>Aún no hay pagos registrados</strong>
                <span class="muted">Aparecerán cuando Stripe confirme los cobros por el webhook.</span>
              </div>
            }
          </div>

          <div class="side">
            <div class="card card-body">
              <h3>Suscripciones por estado</h3>
              <ul class="bars">
                @for (r of subStatusRows(); track r.key) {
                  <li (click)="showSubscriptions('', r.key)" class="clickable">
                    <span class="bar-label">{{ r.key | label }}</span>
                    <span class="bar-track"><span class="bar" [style.width.%]="r.pct"></span></span>
                    <span class="bar-value">{{ r.value }}</span>
                  </li>
                } @empty { <li class="muted small">Sin suscripciones</li> }
              </ul>
              <p class="muted small mt">Gratis: {{ d.freeSubscriptions }} · En prueba: {{ d.trialSubscriptions }}</p>
            </div>
            <div class="card card-body">
              <h3>Pagos del periodo</h3>
              <ul class="bars">
                @for (r of paymentStatusRows(); track r.key) {
                  <li (click)="showPayments(r.key)" class="clickable">
                    <span class="bar-label">{{ r.key | label }}</span>
                    <span class="bar-track"><span class="bar" [class.bad]="r.key === 'failed'" [style.width.%]="r.pct"></span></span>
                    <span class="bar-value">{{ r.value }}</span>
                  </li>
                } @empty { <li class="muted small">Sin pagos en el periodo</li> }
              </ul>
              @if (d.otherCurrencyPayments) {
                <p class="hint warn mt"><app-icon name="alert" [size]="14" /> {{ d.otherCurrencyPayments }} pagos en otra moneda no se suman.</p>
              }
            </div>
          </div>
        </div>

        <!-- ── Por plan ─────────────────────────────────────── -->
        <div class="card">
          <div class="card-header"><h3>Ingresos por plan</h3></div>
          <div class="table-wrap">
            <table class="table">
              <thead>
                <tr><th>Plan</th><th class="num">Precio mensual</th><th class="num">Precio anual</th><th>Stripe</th>
                  <th class="num">Activas</th><th class="num">De pago</th><th class="num">MRR</th><th class="num">Ingresos del periodo</th></tr>
              </thead>
              <tbody>
                @for (p of d.byPlan; track p.planId) {
                  <tr class="clickable" (click)="showSubscriptions('', '', p.planId)">
                    <td><div class="cell-title">{{ p.planName }}</div></td>
                    <td class="num">{{ p.priceMonthly ? money(p.priceMonthly) : 'Gratis' }}</td>
                    <td class="num">{{ p.priceAnnual ? money(p.priceAnnual) : '—' }}</td>
                    <td>
                      @if (!p.priceMonthly) { <span class="muted small">No aplica</span> }
                      @else { <app-badge [value]="p.syncedWithStripe ? 'ok' : 'pending'" [text]="p.syncedWithStripe ? 'Sincronizado' : 'Pendiente'" [tone]="p.syncedWithStripe ? 'success' : 'warning'" /> }
                    </td>
                    <td class="num">{{ p.activeSubscriptions }}</td>
                    <td class="num">{{ p.payingSubscriptions }}</td>
                    <td class="num">{{ money(p.mrr) }}</td>
                    <td class="num"><strong>{{ money(p.revenueInPeriod) }}</strong></td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
        </div>
      } @else if (loading()) {
        <div class="loading-row"><span class="spinner"></span> Cargando finanzas…</div>
      }

      <!-- ── Detalle paginado ─────────────────────────────────── -->
      <div class="card" #detail>
        <div class="card-header detail-header">
          <div class="segmented" role="tablist">
            <button role="tab" [class.active]="tab() === 'pagos'" (click)="q.set({ tab: '' })">Pagos</button>
            <button role="tab" [class.active]="tab() === 'suscripciones'" (click)="q.set({ tab: 'suscripciones' })">Suscripciones</button>
          </div>
          <span class="muted small">Paginado en el servidor</span>
        </div>

        <div class="filters">
          <div class="search">
            <app-icon name="search" [size]="16" />
            <input type="search" [placeholder]="tab() === 'pagos' ? 'Buscar por usuario, email o recibo' : 'Buscar por usuario o email'"
              [ngModel]="search()" (ngModelChange)="onSearch($event)" />
          </div>
          <select [ngModel]="q.get('status')" (ngModelChange)="q.set({ status: $event })" aria-label="Estado">
            <option value="">Todos los estados</option>
            @for (s of tab() === 'pagos' ? paymentStatuses : subStatuses; track s) { <option [value]="s">{{ s | label }}</option> }
          </select>
          <select [ngModel]="q.get('planId')" (ngModelChange)="q.set({ planId: $event })" aria-label="Plan">
            <option value="">Todos los planes</option>
            @for (p of data()?.byPlan ?? []; track p.planId) { <option [value]="p.planId">{{ p.planName }}</option> }
          </select>
          @if (tab() === 'suscripciones') {
            <select [ngModel]="q.get('source')" (ngModelChange)="q.set({ source: $event })" aria-label="Origen">
              <option value="">Stripe y manuales</option>
              <option value="stripe">Pagadas en Stripe</option>
              <option value="manual">Asignadas a mano</option>
            </select>
            <label class="check"><input type="checkbox" [checked]="q.flag('paidOnly')" (change)="q.set({ paidOnly: !q.flag('paidOnly') })" /> Solo planes de pago</label>
          }
        </div>

        @if (listError()) {
          <div class="card-body"><div class="alert alert-error"><app-icon name="alert" /> {{ listError() }}</div></div>
        } @else if (tab() === 'pagos') {
          @if (payments(); as r) {
            @if (r.items.length) {
              <div class="table-wrap" [class.dim]="listLoading()">
                <table class="table">
                  <thead><tr><th>Fecha</th><th>Usuario</th><th>Plan</th><th>Concepto</th><th class="num">Monto</th><th>Estado</th><th>Recibo</th></tr></thead>
                  <tbody>
                    @for (p of r.items; track p.paymentId) {
                      <tr>
                        <td class="nowrap">{{ p.paymentDate | apiDate }}</td>
                        <td><div>{{ p.userName || '—' }}</div><div class="cell-sub">{{ p.userEmail }}</div></td>
                        <td>{{ p.planName }} @if (p.annual) { <span class="muted small">· anual</span> }</td>
                        <td>{{ p.description || '—' }} @if (p.failureReason) { <div class="cell-sub bad">{{ p.failureReason }}</div> }</td>
                        <td class="num nowrap"><strong>{{ money(p.amount, p.currency) }}</strong>
                          @if (p.refunded) { <div class="cell-sub">−{{ money(p.refunded, p.currency) }} reembolso</div> }</td>
                        <td><app-badge [value]="p.status" /></td>
                        <td class="nowrap"><span class="mono small">{{ p.receiptNumber || p.stripeInvoiceId || '—' }}</span></td>
                      </tr>
                    }
                  </tbody>
                </table>
              </div>
              <app-pagination [page]="r.page" [pageSize]="r.pageSize" [totalItems]="r.totalItems" [totalPages]="r.totalPages" (pageChange)="q.set({ page: $event }, false)" />
            } @else {
              <div class="empty"><app-icon name="wallet" [size]="36" /><strong>No hay pagos con estos filtros</strong></div>
            }
          } @else if (listLoading()) { <div class="loading-row"><span class="spinner"></span> Cargando pagos…</div> }
        } @else {
          @if (subscriptions(); as r) {
            @if (r.items.length) {
              <div class="table-wrap" [class.dim]="listLoading()">
                <table class="table">
                  <thead><tr><th>Usuario</th><th>Plan</th><th>Estado</th><th>Origen</th><th class="num">Valor mensual</th><th class="num">Total pagado</th><th>Inicio</th><th>Renovación / fin</th></tr></thead>
                  <tbody>
                    @for (s of r.items; track s.subscriptionId) {
                      <tr>
                        <td><div>{{ s.userName || '—' }}</div><div class="cell-sub">{{ s.userEmail }}</div></td>
                        <td>{{ s.planName }} @if (s.annual) { <span class="muted small">· anual</span> }</td>
                        <td><app-badge [value]="s.isTrial && s.status === 'active' ? 'trialing' : s.status" /></td>
                        <td><app-badge [value]="s.source" /></td>
                        <td class="num">{{ s.monthlyValue ? money(s.monthlyValue) : 'Gratis' }}</td>
                        <td class="num">{{ money(s.totalPaid) }}</td>
                        <td class="nowrap">{{ s.startDate | apiDate: 'date' }}</td>
                        <td class="nowrap">
                          @if (s.canceledAt) { <span class="muted">Cancelada {{ s.canceledAt | apiDate: 'date' }}</span> }
                          @else if (s.endDate) { Termina {{ s.endDate | apiDate: 'date' }} }
                          @else if (s.nextRenewalDate) { Renueva {{ s.nextRenewalDate | apiDate: 'date' }} }
                          @else { <span class="muted">—</span> }
                        </td>
                      </tr>
                    }
                  </tbody>
                </table>
              </div>
              <app-pagination [page]="r.page" [pageSize]="r.pageSize" [totalItems]="r.totalItems" [totalPages]="r.totalPages" (pageChange)="q.set({ page: $event }, false)" />
            } @else {
              <div class="empty"><app-icon name="card" [size]="36" /><strong>No hay suscripciones con estos filtros</strong></div>
            }
          } @else if (listLoading()) { <div class="loading-row"><span class="spinner"></span> Cargando suscripciones…</div> }
        }
      </div>
    </div>
  `,
})
export class FinancePage {
  private readonly api = inject(FinanceApi);
  private readonly notify = inject(NotifyService);
  protected readonly q = queryState();
  private readonly detail = viewChild<ElementRef<HTMLElement>>('detail');

  protected readonly paymentStatuses = PAYMENT_STATUSES;
  protected readonly subStatuses = SUB_STATUSES;
  protected readonly presets = [
    { key: 'month', label: 'Este mes' },
    { key: '30d', label: '30 días' },
    { key: 'year', label: 'Este año' },
  ];

  protected readonly data = signal<FinanceSummary | null>(null);
  protected readonly stripe = signal<StripeStatus | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly syncing = signal(false);

  protected readonly payments = signal<PagedResult<FinancePaymentItem> | null>(null);
  protected readonly subscriptions = signal<PagedResult<FinanceSubscriptionItem> | null>(null);
  protected readonly listLoading = signal(false);
  protected readonly listError = signal<string | null>(null);

  protected readonly tab = computed<Tab>(() => (this.q.get('tab') === 'suscripciones' ? 'suscripciones' : 'pagos'));
  protected readonly search = signal(this.q.get('search'));
  private searchTimer?: ReturnType<typeof setTimeout>;
  private readonly tick = signal(0);

  private readonly today = new Date();
  protected readonly from = computed(() => this.q.get('from') || isoDate(new Date(this.today.getFullYear(), this.today.getMonth(), 1)));
  protected readonly to = computed(() => this.q.get('to') || isoDate(this.today));

  protected readonly activePreset = computed(() => {
    const f = this.from(), t = this.to(), today = isoDate(this.today);
    if (t !== today) return '';
    if (f === isoDate(new Date(this.today.getFullYear(), this.today.getMonth(), 1))) return 'month';
    if (f === isoDate(new Date(this.today.getTime() - 29 * 86400000))) return '30d';
    if (f === isoDate(new Date(this.today.getFullYear(), 0, 1))) return 'year';
    return '';
  });

  protected readonly hasMonthlyRevenue = computed(() => (this.data()?.monthly ?? []).some((m) => m.gross > 0 || m.refunds > 0));

  protected readonly monthly = computed(() => {
    const d = this.data();
    const list = d?.monthly ?? [];
    const max = Math.max(1, ...list.map((m) => m.net));
    return list.map((m) => {
      const [y, mo] = m.month.split('-').map(Number);
      return {
        month: m.month,
        label: `${MONTHS[(mo || 1) - 1]} ${String(y).slice(2)}`,
        pct: Math.max(0, (m.net / max) * 92),
        short: m.net ? this.compact(m.net) : '',
        tooltip: `${MONTHS[(mo || 1) - 1]} ${y}: neto ${this.money(m.net)} (bruto ${this.money(m.gross)}, reembolsos ${this.money(m.refunds)}) · ${m.payments} pagos · +${m.newSubscriptions} / −${m.cancellations} suscripciones`,
      };
    });
  });

  protected readonly subStatusRows = computed(() => rows(this.data()?.subscriptionsByStatus));
  protected readonly paymentStatusRows = computed(() => rows(this.data()?.paymentsByStatus));

  constructor() {
    effect(() => {
      this.tick();
      this.loadSummary(this.from(), this.to());
    });
    effect(() => {
      this.tick();
      this.loadStripe();
    });
    effect(() => {
      this.tick();
      const page = this.q.page();
      const search = this.q.get('search');
      const status = this.q.get('status');
      const planId = this.q.get('planId') || undefined;
      if (this.tab() === 'pagos') {
        this.loadPayments({ status, planId, search, from: this.from(), to: this.to(), page, pageSize: PAGE_SIZE });
      } else {
        this.loadSubscriptions({
          status,
          planId,
          search,
          source: (this.q.get('source') as '' | 'stripe' | 'manual') || '',
          paidOnly: this.q.flag('paidOnly') ? true : null,
          page,
          pageSize: PAGE_SIZE,
        });
      }
    });
  }

  reload(): void {
    this.tick.update((n) => n + 1);
  }

  applyPreset(key: string): void {
    const t = this.today;
    const from =
      key === 'month' ? new Date(t.getFullYear(), t.getMonth(), 1)
      : key === '30d' ? new Date(t.getTime() - 29 * 86400000)
      : new Date(t.getFullYear(), 0, 1);
    this.q.set({ from: isoDate(from), to: isoDate(t) });
  }

  private loadSummary(from: string, to: string): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.summary({ from, to }).subscribe({
      next: (d) => { this.data.set(d); this.loading.set(false); },
      error: (err) => { this.error.set(errorMessage(err)); this.loading.set(false); },
    });
  }

  private loadStripe(): void {
    this.api.stripeStatus().subscribe({ next: (s) => this.stripe.set(s), error: () => this.stripe.set(null) });
  }

  private loadPayments(query: Parameters<FinanceApi['payments']>[0]): void {
    this.listLoading.set(true);
    this.listError.set(null);
    this.subscriptions.set(null);
    this.api.payments(query).subscribe({
      next: (r) => { this.payments.set(r); this.listLoading.set(false); },
      error: (err) => { this.listError.set(errorMessage(err)); this.listLoading.set(false); },
    });
  }

  private loadSubscriptions(query: Parameters<FinanceApi['subscriptions']>[0]): void {
    this.listLoading.set(true);
    this.listError.set(null);
    this.payments.set(null);
    this.api.subscriptions(query).subscribe({
      next: (r) => { this.subscriptions.set(r); this.listLoading.set(false); },
      error: (err) => { this.listError.set(errorMessage(err)); this.listLoading.set(false); },
    });
  }

  syncPlans(): void {
    this.syncing.set(true);
    this.api.syncPlans().subscribe({
      next: ({ data, message }) => {
        this.syncing.set(false);
        this.notify.success(`${message} ${data.productsCreated} productos y ${data.pricesCreated} precios creados.`);
        this.reload();
      },
      error: (err) => { this.syncing.set(false); this.notify.error(errorMessage(err)); },
    });
  }

  onSearch(value: string): void {
    this.search.set(value);
    clearTimeout(this.searchTimer);
    this.searchTimer = setTimeout(() => this.q.set({ search: value.trim() }), 350);
  }

  showPayments(status: string): void {
    this.search.set('');
    this.q.set({ tab: '', status, search: '', source: '', paidOnly: '', planId: '' });
    this.scrollToDetail();
  }

  showSubscriptions(source: '' | 'stripe' | 'manual', status = '', planId = ''): void {
    this.search.set('');
    this.q.set({ tab: 'suscripciones', source, status, planId, search: '', paidOnly: source === 'manual' ? true : '' });
    this.scrollToDetail();
  }

  protected money(cents: number, currency?: string): string {
    const cur = (currency || this.data()?.currency || 'USD').toUpperCase();
    try {
      return new Intl.NumberFormat('es-CO', { style: 'currency', currency: cur, maximumFractionDigits: cur === 'COP' ? 0 : 2 }).format((cents || 0) / 100);
    } catch {
      return `${((cents || 0) / 100).toFixed(2)} ${cur}`;
    }
  }

  private compact(cents: number): string {
    const v = cents / 100;
    if (Math.abs(v) >= 1_000_000) return `${(v / 1_000_000).toFixed(1)}M`;
    if (Math.abs(v) >= 1000) return `${(v / 1000).toFixed(1)}k`;
    return v.toFixed(0);
  }

  protected abs(v: number): number {
    return Math.abs(v);
  }

  private scrollToDetail(): void {
    setTimeout(() => this.detail()?.nativeElement.scrollIntoView({ behavior: 'smooth', block: 'start' }), 50);
  }
}

function rows(map: Record<string, number> | undefined): { key: string; value: number; pct: number }[] {
  const entries = Object.entries(map ?? {}).sort((a, b) => b[1] - a[1]);
  const max = Math.max(1, ...entries.map(([, v]) => v));
  return entries.map(([key, value]) => ({ key, value, pct: (value / max) * 100 }));
}
