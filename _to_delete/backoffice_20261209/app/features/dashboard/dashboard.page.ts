import { Component, computed, inject, signal } from '@angular/core';
import { RouterLink } from '@angular/router';
import { errorMessage } from '../../core/api';
import { AuthService } from '../../core/auth/auth.service';
import { label } from '../../core/labels';
import {
  ALL_ROLES,
  BackOfficeDashboard,
  PQRS_STATUSES,
  PQRS_TYPES,
  TICKET_PRIORITIES,
  TICKET_STATUSES,
} from '../../core/models';
import { DashboardApi } from '../../core/services/backoffice.api';
import { IconComponent } from '../../shared/ui';

interface Tile {
  label: string;
  value: number;
  hint: string;
  link: string;
  query?: Record<string, string>;
  tone?: 'danger' | 'warning';
  icon: string;
}

interface Breakdown {
  title: string;
  rows: { key: string; label: string; value: number; pct: number }[];
  total: number;
}

function breakdown(title: string, data: Record<string, number> | undefined, order: string[]): Breakdown {
  const source = data ?? {};
  const keys = [...order, ...Object.keys(source).filter((k) => !order.includes(k))];
  const rows = keys.map((key) => ({ key, label: label(key), value: source[key] ?? 0, pct: 0 }));
  const max = Math.max(1, ...rows.map((r) => r.value));
  const total = rows.reduce((s, r) => s + r.value, 0);
  rows.forEach((r) => (r.pct = (r.value / max) * 100));
  return { title, rows, total };
}

@Component({
  selector: 'app-dashboard-page',
  imports: [RouterLink, IconComponent],
  styleUrl: './dashboard.page.scss',
  template: `
    <div class="page">
      <div class="page-header">
        <div>
          <h1>Hola, {{ firstName() }}</h1>
          <p>Resumen de usuarios, PQRS y tickets de soporte.</p>
        </div>
        <button class="btn btn-ghost" (click)="load()" [disabled]="loading()">
          <app-icon name="refresh" [size]="16" /> Actualizar
        </button>
      </div>

      @if (error()) {
        <div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div>
      }

      @if (data(); as d) {
        @for (group of groups(); track group.title) {
          <section>
            <h2 class="group-title">{{ group.title }}</h2>
            <div class="tiles">
              @for (t of group.tiles; track t.label) {
                <a class="card tile" [class]="'card tile ' + (t.value > 0 && t.tone ? 'tile-' + t.tone : '')"
                  [routerLink]="t.link" [queryParams]="t.query ?? null">
                  <div class="tile-top"><span>{{ t.label }}</span><app-icon [name]="t.icon" [size]="18" /></div>
                  <strong>{{ t.value }}</strong>
                  <small>{{ t.hint }}</small>
                </a>
              }
            </div>
          </section>
        }

        <section>
          <h2 class="group-title">Distribución</h2>
          <div class="breakdowns">
            @for (b of breakdowns(); track b.title) {
              <div class="card card-body">
                <div class="row"><h3 class="grow">{{ b.title }}</h3><span class="muted small">Total {{ b.total }}</span></div>
                <ul class="bars">
                  @for (r of b.rows; track r.key) {
                    <li [title]="r.label + ': ' + r.value">
                      <span class="bar-label">{{ r.label }}</span>
                      <span class="bar-track"><span class="bar" [style.width.%]="r.pct" [class.zero]="r.value === 0"></span></span>
                      <span class="bar-value">{{ r.value }}</span>
                    </li>
                  }
                </ul>
              </div>
            }
          </div>
        </section>
      } @else if (loading()) {
        <div class="loading-row"><span class="spinner"></span> Cargando indicadores…</div>
      }
    </div>
  `,
})
export class DashboardPage {
  private readonly api = inject(DashboardApi);
  private readonly auth = inject(AuthService);

  protected readonly data = signal<BackOfficeDashboard | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly firstName = computed(() => this.auth.profile()?.firstName || this.auth.displayName());

  protected readonly groups = computed(() => {
    const d = this.data();
    if (!d) return [];
    const groups: { title: string; tiles: Tile[] }[] = [
      {
        title: 'PQRS',
        tiles: [
          { label: 'Abiertas', value: d.openPqrs, hint: 'Radicadas o en trámite', link: '/pqrs', query: { openOnly: 'true' }, icon: 'inbox' },
          { label: 'Vencidas', value: d.overduePqrs, hint: 'Superaron los 15 días hábiles', link: '/pqrs', query: { overdue: 'true' }, tone: 'danger', icon: 'alert' },
          { label: 'Por vencer', value: d.pqrsDueInNext3BusinessDays, hint: 'En los próximos 3 días hábiles', link: '/pqrs', query: { openOnly: 'true' }, tone: 'warning', icon: 'clock' },
        ],
      },
      {
        title: 'Tickets de soporte',
        tiles: [
          { label: 'Abiertos', value: d.openTickets, hint: 'Sin resolver', link: '/tickets', query: { openOnly: 'true' }, icon: 'ticket' },
          { label: 'SLA vencido', value: d.overdueTickets, hint: 'Pasaron su tiempo de respuesta', link: '/tickets', query: { overdue: 'true' }, tone: 'danger', icon: 'alert' },
          { label: 'Sin asignar', value: d.unassignedTickets, hint: 'Nadie los ha tomado', link: '/tickets', query: { unassigned: 'true' }, tone: 'warning', icon: 'user' },
        ],
      },
    ];
    if (this.auth.isAdmin()) {
      groups.push({
        title: 'Usuarios',
        tiles: [
          { label: 'Total', value: d.totalUsers, hint: 'Registrados en la plataforma', link: '/usuarios', icon: 'users' },
          { label: 'Activos (30 días)', value: d.activeUsersLast30Days, hint: 'Iniciaron sesión', link: '/usuarios', icon: 'check' },
          { label: 'Nuevos (30 días)', value: d.newUsersLast30Days, hint: 'Cuentas creadas', link: '/usuarios', icon: 'plus' },
          { label: 'Bloqueados', value: d.disabledUsers, hint: 'Sin acceso', link: '/usuarios', query: { active: 'false' }, tone: 'warning', icon: 'lock' },
        ],
      });
    }
    return groups;
  });

  protected readonly breakdowns = computed(() => {
    const d = this.data();
    if (!d) return [];
    const list = [
      breakdown('PQRS por estado', d.pqrsByStatus, PQRS_STATUSES),
      breakdown('PQRS por tipo', d.pqrsByType, PQRS_TYPES),
      breakdown('Tickets por estado', d.ticketsByStatus, TICKET_STATUSES),
      breakdown('Tickets abiertos por prioridad', d.openTicketsByPriority, TICKET_PRIORITIES),
    ];
    if (this.auth.isAdmin()) list.push(breakdown('Usuarios por rol', d.usersByRole, ALL_ROLES));
    return list;
  });

  constructor() {
    this.load();
  }

  load(): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.get().subscribe({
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
}
