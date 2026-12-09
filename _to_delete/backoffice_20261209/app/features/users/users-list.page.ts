import { Component, computed, effect, inject, signal } from '@angular/core';
import { FormBuilder, FormsModule, ReactiveFormsModule, Validators } from '@angular/forms';
import { Router } from '@angular/router';
import { errorMessage } from '../../core/api';
import { ALL_ROLES, AdminCreatedUser, AdminUserListItem, PagedResult, RoleName, SubscriptionType } from '../../core/models';
import { AdminUsersApi, PlansApi } from '../../core/services/backoffice.api';
import { ApiDatePipe, FullNamePipe, InitialsPipe, LabelPipe, RelativeTimePipe } from '../../shared/pipes';
import { queryState } from '../../shared/query-state';
import { BadgeComponent, IconComponent, ModalComponent, PaginationComponent, SecretComponent } from '../../shared/ui';
import { GeoFieldsComponent } from '../../shared/geo-fields';
import { GeoLocation } from '../../core/services/geo.api';

const PAGE_SIZE = 20;

@Component({
  selector: 'app-users-list-page',
  imports: [
    FormsModule,
    ReactiveFormsModule,
    IconComponent,
    BadgeComponent,
    PaginationComponent,
    ModalComponent,
    SecretComponent,
    ApiDatePipe,
    RelativeTimePipe,
    LabelPipe,
    FullNamePipe,
    InitialsPipe,
    GeoFieldsComponent,
  ],
  template: `
    <div class="page">
      <div class="page-header">
        <div>
          <h1>Usuarios</h1>
          <p>Cuentas, roles, bloqueos y contraseñas.</p>
        </div>
        <button class="btn btn-primary" (click)="openCreate()"><app-icon name="plus" [size]="16" /> Nuevo usuario</button>
      </div>

      <div class="card">
        <div class="filters">
          <div class="search">
            <app-icon name="search" [size]="16" />
            <input type="search" placeholder="Buscar por nombre, correo o documento" [ngModel]="search()" (ngModelChange)="onSearch($event)" />
          </div>
          <select [ngModel]="q.get('role')" (ngModelChange)="q.set({ role: $event })" aria-label="Rol">
            <option value="">Todos los roles</option>
            @for (r of roles; track r) { <option [value]="r">{{ r | label }}</option> }
          </select>
          <select [ngModel]="q.get('planId')" (ngModelChange)="q.set({ planId: $event })" aria-label="Plan">
            <option value="">Todos los planes</option>
            @for (p of plans(); track p.subscriptionTypeId) { <option [value]="p.subscriptionTypeId">Plan {{ p.name }} (asignado)</option> }
          </select>
          <select [ngModel]="q.get('active')" (ngModelChange)="q.set({ active: $event })" aria-label="Estado">
            <option value="">Activos y bloqueados</option>
            <option value="true">Solo activos</option>
            <option value="false">Solo bloqueados</option>
          </select>
          <app-geo-fields mode="filter" [value]="geoFilter()"
            (valueChange)="q.set({ country: $event.countryCode ?? '', subdivision: $event.subdivisionCode ?? '' })" />
          @if (hasFilters()) {
            <button class="btn btn-ghost btn-sm" (click)="q.clear(); search.set('')">Limpiar</button>
          }
        </div>

        @if (error()) {
          <div class="card-body"><div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div></div>
        } @else if (loading() && !result()) {
          <div class="loading-row"><span class="spinner"></span> Cargando usuarios…</div>
        } @else if (result()?.items?.length) {
          <div class="table-wrap">
            <table class="table">
              <thead>
                <tr><th>Usuario</th><th>Documento</th><th>Ubicación</th><th>Roles</th><th>Plan</th><th>Estado</th><th>Último acceso</th><th>Creado</th></tr>
              </thead>
              <tbody>
                @for (u of result()!.items; track u.userId) {
                  <tr class="clickable" (click)="open(u)">
                    <td>
                      <div class="row">
                        <span class="avatar">{{ (u | fullName) | initials }}</span>
                        <div>
                          <div class="cell-title">{{ u | fullName }}</div>
                          <div class="cell-sub">{{ u.email }}</div>
                        </div>
                      </div>
                    </td>
                    <td>{{ u.dni || '—' }}</td>
                    <td class="muted">{{ u.location || '—' }}</td>
                    <td><div class="row row-wrap">@for (r of u.roles; track r) { <app-badge [value]="r" /> }</div></td>
                    <td>
                      @if (u.planName) { <app-badge tone="primary" [text]="u.planName" /> }
                      @else { <span class="muted small">{{ defaultPlanName() }}</span> }
                    </td>
                    <td>
                      <div class="row row-wrap">
                        <app-badge [tone]="u.isActive ? 'success' : 'danger'" [text]="u.isActive ? 'Activo' : 'Bloqueado'" />
                        @if (u.mustChangePassword) { <app-badge tone="warning" text="Clave temporal" /> }
                      </div>
                    </td>
                    <td class="nowrap muted" [title]="u.lastLoginAt | apiDate">{{ u.lastLoginAt ? (u.lastLoginAt | relative) : 'Nunca' }}</td>
                    <td class="nowrap muted">{{ u.createdAt | apiDate: 'date' }}</td>
                  </tr>
                }
              </tbody>
            </table>
          </div>
          <app-pagination [page]="result()!.page" [pageSize]="result()!.pageSize" [totalItems]="result()!.totalItems"
            [totalPages]="result()!.totalPages" (pageChange)="q.set({ page: $event }, false)" />
        } @else {
          <div class="empty"><app-icon name="users" [size]="36" /><strong>No hay usuarios con estos filtros</strong></div>
        }
      </div>
    </div>

    @if (showCreate()) {
      <app-modal [title]="created() ? 'Usuario creado' : 'Nuevo usuario'" (closed)="closeCreate()">
        @if (created(); as c) {
          <p>Se creó la cuenta de <strong>{{ c.user | fullName }}</strong> ({{ c.user.email }}). Esta es su contraseña temporal:</p>
          <app-secret [value]="c.temporaryPassword" />
        } @else {
          <form class="form-grid" [formGroup]="form" (ngSubmit)="create()" id="create-user">
            <label class="field"><span>Nombre *</span><input type="text" formControlName="firstName" /></label>
            <label class="field"><span>Apellido</span><input type="text" formControlName="lastName" /></label>
            <label class="field full"><span>Correo *</span><input type="email" formControlName="email" /></label>
            <label class="field"><span>Documento</span><input type="text" formControlName="dni" /></label>
            <app-geo-fields [value]="newLocation()" (valueChange)="newLocation.set($event)" />
            <div class="field full">
              <span>Roles *</span>
              <div class="row row-wrap" style="gap: 16px">
                @for (r of roles; track r) {
                  <label class="check"><input type="checkbox" [checked]="newRoles().includes(r)" (change)="toggleRole(r)" /> {{ r | label }}</label>
                }
              </div>
            </div>
            @if (createError()) {
              <div class="alert alert-error full"><app-icon name="alert" /> {{ createError() }}</div>
            }
            <p class="hint full">Se generará una contraseña temporal que verás una sola vez. El usuario deberá cambiarla al ingresar.</p>
          </form>
        }
        <ng-container modal-actions>
          @if (created(); as c) {
            <button class="btn btn-ghost" (click)="closeCreate()">Cerrar</button>
            <button class="btn btn-primary" (click)="goTo(c.user.userId)">Ver usuario</button>
          } @else {
            <button class="btn btn-ghost" type="button" (click)="closeCreate()">Cancelar</button>
            <button class="btn btn-primary" type="submit" form="create-user" [disabled]="saving() || form.invalid || !newRoles().length">
              @if (saving()) { <span class="spinner"></span> } Crear usuario
            </button>
          }
        </ng-container>
      </app-modal>
    }
  `,
})
export class UsersListPage {
  private readonly api = inject(AdminUsersApi);
  private readonly router = inject(Router);
  protected readonly q = queryState();

  protected readonly roles = ALL_ROLES;
  protected readonly result = signal<PagedResult<AdminUserListItem> | null>(null);
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly search = signal(this.q.get('search'));
  protected readonly plans = signal<SubscriptionType[]>([]);
  protected readonly defaultPlanName = computed(() => {
    const def = this.plans().find((p) => p.isDefault);
    return def ? `${def.name} (por defecto)` : 'Por defecto';
  });
  /** Filtro de ubicación (?country=CO&subdivision=CO-COR). */
  protected readonly geoFilter = computed<GeoLocation>(() => ({
    countryCode: this.q.get('country') || null,
    subdivisionCode: this.q.get('subdivision') || null,
  }));
  protected readonly newLocation = signal<GeoLocation>({ countryCode: 'CO' });
  protected readonly hasFilters = computed(() => Object.keys(this.q.params()).some((k) => k !== 'page'));
  private searchTimer?: ReturnType<typeof setTimeout>;
  private readonly reloadTick = signal(0);

  // Crear
  protected readonly showCreate = signal(false);
  protected readonly saving = signal(false);
  protected readonly createError = signal<string | null>(null);
  protected readonly created = signal<AdminCreatedUser | null>(null);
  protected readonly newRoles = signal<RoleName[]>(['Coach']);
  protected readonly form = inject(FormBuilder).nonNullable.group({
    firstName: ['', [Validators.required, Validators.maxLength(100)]],
    lastName: ['', Validators.maxLength(100)],
    email: ['', [Validators.required, Validators.email, Validators.maxLength(150)]],
    dni: ['', Validators.maxLength(30)],
  });

  constructor() {
    inject(PlansApi).list().subscribe({ next: (list) => this.plans.set(list), error: () => this.plans.set([]) });
    effect(() => {
      this.reloadTick();
      const active = this.q.get('active');
      this.load({
        search: this.q.get('search'),
        role: this.q.get('role') as RoleName | '',
        planId: this.q.get('planId') || undefined,
        countryCode: this.q.get('country') || undefined,
        subdivisionCode: this.q.get('subdivision') || undefined,
        active: active === '' ? null : active === 'true',
        page: this.q.page(),
      });
    });
  }

  private load(query: {
    search: string;
    role: RoleName | '';
    planId?: string;
    countryCode?: string;
    subdivisionCode?: string;
    active: boolean | null;
    page: number;
  }): void {
    this.loading.set(true);
    this.error.set(null);
    this.api.search({ ...query, pageSize: PAGE_SIZE }).subscribe({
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

  onSearch(value: string): void {
    this.search.set(value);
    clearTimeout(this.searchTimer);
    this.searchTimer = setTimeout(() => this.q.set({ search: value.trim() }), 350);
  }

  open(u: AdminUserListItem): void {
    void this.router.navigate(['/usuarios', u.userId]);
  }

  goTo(userId: string): void {
    this.showCreate.set(false);
    void this.router.navigate(['/usuarios', userId]);
  }

  openCreate(): void {
    this.form.reset();
    this.newLocation.set({ countryCode: 'CO' });
    this.newRoles.set(['Coach']);
    this.created.set(null);
    this.createError.set(null);
    this.showCreate.set(true);
  }

  closeCreate(): void {
    const reload = !!this.created();
    this.showCreate.set(false);
    this.created.set(null);
    if (reload) this.reloadTick.update((n) => n + 1);
  }

  toggleRole(role: RoleName): void {
    this.newRoles.update((list) => (list.includes(role) ? list.filter((r) => r !== role) : [...list, role]));
  }

  create(): void {
    if (this.form.invalid || !this.newRoles().length) return;
    this.saving.set(true);
    this.createError.set(null);
    const v = this.form.getRawValue();
    this.api
      .create({
        firstName: v.firstName.trim(),
        lastName: v.lastName.trim() || null,
        email: v.email.trim(),
        dni: v.dni.trim() || null,
        country: this.newLocation().countryName ?? null,
        countryCode: this.newLocation().countryCode ?? null,
        subdivisionCode: this.newLocation().subdivisionCode ?? null,
        municipalityCode: this.newLocation().municipalityCode ?? null,
        city: this.newLocation().city ?? null,
        roles: this.newRoles(),
      })
      .subscribe({
        next: (c) => {
          this.saving.set(false);
          this.created.set(c);
        },
        error: (err) => {
          this.saving.set(false);
          this.createError.set(errorMessage(err));
        },
      });
  }
}
