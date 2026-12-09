import { Component, computed, effect, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { Router } from '@angular/router';
import { errorMessage } from '../../core/api';
import { AuthService } from '../../core/auth/auth.service';
import { PQRS_STATUSES, PQRS_TYPES, PagedResult, PqrsListItem, PqrsQuery, PqrsStatus, PqrsType } from '../../core/models';
import { PqrsApi } from '../../core/services/backoffice.api';
import { ApiDatePipe, LabelPipe } from '../../shared/pipes';
import { queryState } from '../../shared/query-state';
import { BadgeComponent, IconComponent, PaginationComponent } from '../../shared/ui';
import { DueComponent } from './due.component';

const PAGE_SIZE = 20;

@Component({
  selector: 'app-pqrs-list-page',
  imports: [FormsModule, IconComponent, BadgeComponent, PaginationComponent, ApiDatePipe, LabelPipe, DueComponent],
  template: `
    <div class="page">
      <div class="page-header">
        <div>
          <h1>PQRS</h1>
          <p>Peticiones, quejas, reclamos y sugerencias. Plazo legal: 15 días hábiles (Ley 1755 de 2015).</p>
        </div>
      </div>

      <div class="card">
        <div class="chips">
          <button class="chip" [class.active]="q.flag('openOnly')" (click)="toggle('openOnly')">Abiertas</button>
          <button class="chip" [class.active]="q.flag('overdue')" (click)="toggle('overdue')">Vencidas</button>
          <button class="chip" [class.active]="q.flag('unassigned')" (click)="toggle('unassigned')">Sin asignar</button>
          <button class="chip" [class.active]="mine()" (click)="toggleMine()">Asignadas a mí</button>
        </div>
        <div class="filters">
          <div class="search">
            <app-icon name="search" [size]="16" />
            <input type="search" placeholder="Buscar por radicado, asunto o solicitante" [ngModel]="search()"
              (ngModelChange)="onSearch($event)" />
          </div>
          <select [ngModel]="q.get('status')" (ngModelChange)="q.set({ status: $event })" aria-label="Estado">
            <option value="">Todos los estados</option>
            @for (s of statuses; track s) { <option [value]="s">{{ s | label }}</option> }
          </select>
          <select [ngModel]="q.get('type')" (ngModelChange)="q.set({ type: $event })" aria-label="Tipo">
            <option value="">Todos los tipos</option>
            @for (t of types; track t) { <option [value]="t">{{ t | label }}</option> }
          </select>
          @if (hasFilters()) {
            <button class="btn btn-ghost btn-sm" (click)="q.clear(); search.set('')">Limpiar</button>
          }
        </div>

        @if (error()) {
          <div class="card-body"><div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div></div>
        } @else if (loading() && !result()) {
          <div class="loading-row"><span class="spinner"></span> Cargando PQRS…</div>
        } @else if (result()?.items?.length) {
          <div class="table-wrap">
            <table class="table">
              <thead>
                <tr>
                  <th>Radicado</th><th>Asunto</th><th>Tipo</th><th>Estado</th><th>Vence</th><th>Responsable</th><th>Radicada</th>
                </tr>
              </thead>
              <tbody>
                @for (p of result()!.items; track p.pqrsId) {
                  <tr class="clickable" (click)="open(p)">
                    <td class="mono nowrap">{{ p.filingNumber }}</td>
                    <td>
                      <div class="cell-title">{{ p.subject }}</div>
                      <div class="cell-sub">{{ p.requesterName || 'Solicitante' }}</div>
                    </td>
                    <td><app-badge [value]="p.type" /></td>
                    <td><app-badge [value]="p.status" /></td>
                    <td class="nowrap"><app-due [item]="p" /></td>
                    <td>{{ p.assignedToName || '—' }}</td>
                    <td class="nowrap muted">{{ p.createdAt | apiDate: 'date' }}</td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
          <app-pagination [page]="result()!.page" [pageSize]="result()!.pageSize" [totalItems]="result()!.totalItems"
            [totalPages]="result()!.totalPages" (pageChange)="q.set({ page: $event }, false)" />
        } @else {
          <div class="empty"><app-icon name="inbox" [size]="36" /><strong>No hay PQRS con estos filtros</strong></div>
        }
      </div>
    </div>
  `,
})
export class PqrsListPage {
  private readonly api = inject(PqrsApi);
  private readonly router = inject(Router);
  private readonly auth = inject(AuthService);
  protected readonly q = queryState();

  protected readonly statuses = PQRS_STATUSES;
  protected readonly types = PQRS_TYPES;
  protected readonly result = signal<PagedResult<PqrsListItem> | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly search = signal(this.q.get('search'));
  protected readonly mine = computed(() => !!this.q.get('assignedToId') && this.q.get('assignedToId') === this.auth.userId());
  protected readonly hasFilters = computed(() => Object.keys(this.q.params()).some((k) => k !== 'page'));

  private searchTimer?: ReturnType<typeof setTimeout>;

  private readonly query = computed<PqrsQuery>(() => ({
    status: this.q.get('status') as PqrsStatus | '',
    type: this.q.get('type') as PqrsType | '',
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

  private load(query: PqrsQuery): void {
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

  open(p: PqrsListItem): void {
    void this.router.navigate(['/pqrs', p.pqrsId]);
  }
}
