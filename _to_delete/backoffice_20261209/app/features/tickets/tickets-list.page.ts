import { Component, computed, effect, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { errorMessage } from '../../core/api';
import { AuthService } from '../../core/auth/auth.service';
import {
  PagedResult,
  TICKET_CATEGORIES,
  TICKET_PRIORITIES,
  TICKET_STATUSES,
  TicketCategory,
  TicketListItem,
  TicketPriority,
  TicketQuery,
  TicketStatus,
} from '../../core/models';
import { TicketsApi } from '../../core/services/backoffice.api';
import { ApiDatePipe, LabelPipe, RelativeTimePipe } from '../../shared/pipes';
import { queryState } from '../../shared/query-state';
import { BadgeComponent, IconComponent, PaginationComponent } from '../../shared/ui';

const PAGE_SIZE = 20;

@Component({
  selector: 'app-tickets-list-page',
  imports: [FormsModule, IconComponent, BadgeComponent, PaginationComponent, ApiDatePipe, LabelPipe, RelativeTimePipe],
  template: `
    <div class="page">
      <div class="page-header">
        <div>
          <h1>Tickets de soporte</h1>
          <p>SLA por prioridad: Urgente 4 h · Alta 24 h · Media 72 h · Baja 120 h.</p>
        </div>
      </div>

      <div class="card">
        <div class="chips">
          <button class="chip" [class.active]="q.flag('openOnly')" (click)="toggle('openOnly')">Abiertos</button>
          <button class="chip" [class.active]="q.flag('overdue')" (click)="toggle('overdue')">SLA vencido</button>
          <button class="chip" [class.active]="q.flag('unassigned')" (click)="toggle('unassigned')">Sin asignar</button>
          <button class="chip" [class.active]="mine()" (click)="toggleMine()">Asignados a mí</button>
        </div>
        <div class="filters">
          <div class="search">
            <app-icon name="search" [size]="16" />
            <input type="search" placeholder="Buscar por número, asunto o usuario" [ngModel]="search()" (ngModelChange)="onSearch($event)" />
          </div>
          <select [ngModel]="q.get('status')" (ngModelChange)="q.set({ status: $event })" aria-label="Estado">
            <option value="">Todos los estados</option>
            @for (s of statuses; track s) { <option [value]="s">{{ s | label }}</option> }
          </select>
          <select [ngModel]="q.get('priority')" (ngModelChange)="q.set({ priority: $event })" aria-label="Prioridad">
            <option value="">Todas las prioridades</option>
            @for (p of priorities; track p) { <option [value]="p">{{ p | label }}</option> }
          </select>
          <select [ngModel]="q.get('category')" (ngModelChange)="q.set({ category: $event })" aria-label="Categoría">
            <option value="">Todas las categorías</option>
            @for (c of categories; track c) { <option [value]="c">{{ c | label }}</option> }
          </select>
          @if (hasFilters()) {
            <button class="btn btn-ghost btn-sm" (click)="q.clear(); search.set('')">Limpiar</button>
          }
        </div>

        @if (error()) {
          <div class="card-body"><div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div></div>
        } @else if (loading() && !result()) {
          <div class="loading-row"><span class="spinner"></span> Cargando tickets…</div>
        } @else if (result()?.items?.length) {
          <div class="table-wrap">
            <table class="table">
              <thead>
                <tr><th>Número</th><th>Asunto</th><th>Prioridad</th><th>Estado</th><th>SLA</th><th>Responsable</th><th>Actualizado</th></tr>
              </thead>
              <tbody>
                @for (t of result()!.items; track t.ticketId) {
                  <tr class="clickable" (click)="open(t)">
                    <td class="mono nowrap">{{ t.ticketNumber }}</td>
                    <td>
                      <div class="cell-title">{{ t.subject }}</div>
                      <div class="cell-sub">{{ t.requesterName || 'Usuario' }} · {{ t.category | label }}</div>
                    </td>
                    <td><app-badge [value]="t.priority" /></td>
                    <td><app-badge [value]="t.status" /></td>
                    <td class="nowrap">
                      @if (isClosed(t)) {
                        <span class="muted small">—</span>
                      } @else {
                        <span class="due" [class.due-overdue]="t.isOverdue" [class.due-ok]="!t.isOverdue" [title]="t.dueAt | apiDate">
                          @if (t.isOverdue) { <app-icon name="alert" [size]="14" /> Vencido {{ t.dueAt | relative }} }
                          @else { <app-icon name="clock" [size]="14" /> {{ t.dueAt | relative }} }
                        </span>
                      }
                      @if (!t.firstResponseAt && !isClosed(t)) { <div class="cell-sub">Sin primera respuesta</div> }
                    </td>
                    <td>{{ t.assignedToName || '—' }}</td>
                    <td class="nowrap muted">{{ t.updatedAt || t.createdAt | relative }}</td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
          <app-pagination [page]="result()!.page" [pageSize]="result()!.pageSize" [totalItems]="result()!.totalItems"
            [totalPages]="result()!.totalPages" (pageChange)="q.set({ page: $event }, false)" />
        } @else {
          <div class="empty"><app-icon name="ticket" [size]="36" /><strong>No hay tickets con estos filtros</strong></div>
        }
      </div>
    </div>
  `,
})
export class TicketsListPage {
  private readonly api = inject(TicketsApi);
  private readonly router = inject(Router);
  private readonly auth = inject(AuthService);
  protected readonly q = queryState();

  protected readonly statuses = TICKET_STATUSES;
  protected readonly priorities = TICKET_PRIORITIES;
  protected readonly categories = TICKET_CATEGORIES;
  protected readonly result = signal<PagedResult<TicketListItem> | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly search = signal(this.q.get('search'));
  protected readonly mine = computed(() => !!this.q.get('assignedToId') && this.q.get('assignedToId') === this.auth.userId());
  protected readonly hasFilters = computed(() => Object.keys(this.q.params()).some((k) => k !== 'page'));
  private searchTimer?: ReturnType<typeof setTimeout>;

  private readonly query = computed<TicketQuery>(() => ({
    status: this.q.get('status') as TicketStatus | '',
    priority: this.q.get('priority') as TicketPriority | '',
    category: this.q.get('category') as TicketCategory | '',
    search: this.q.get('search'),
    assignedToId: this.q.get('assignedToId') || undefined,
    unassigned: this.q.flag('unassigned') || undefined,
    overdue: this.q.flag('overdue') || undefined,
    openOnly: this.q.flag('openOnly') || undefined,
    page: this.q.page(),
    pageSize: PAGE_SIZE,
  }));

  constructor() {
    effect(() => this.load(this.query()));
  }

  private load(query: TicketQuery): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.search(query).subscribe({
      next: (r) => {
        this.result.set(r);
        this.loading.set(false);
      },
      error: (err) => {
        this.error.set(errorMessage(err));
        this.loading.set(false);
      },
    });
  }

  isClosed(t: TicketListItem): boolean {
    return t.status === 'Resuelto' || t.status === 'Cerrado';
  }

  toggle(key: 'openOnly' | 'overdue' | 'unassigned'): void {
    const changes: Record<string, string> = { [key]: this.q.flag(key) ? '' : 'true' };
    if (key === 'unassigned' && !this.q.flag(key)) changes['assignedToId'] = '';
    this.q.set(changes);
  }

  toggleMine(): void {
    this.q.set({ assignedToId: this.mine() ? '' : this.auth.userId(), unassigned: '' });
  }

  onSearch(value: string): void {
    this.search.set(value);
    clearTimeout(this.searchTimer);
    this.searchTimer = setTimeout(() => this.q.set({ search: value.trim() }), 350);
  }

  open(t: TicketListItem): void {
    void this.router.navigate(['/tickets', t.ticketId]);
  }
}
