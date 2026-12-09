import { Component, computed, inject, input, signal } from '@angular/core';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { Observable } from 'rxjs';
import { errorMessage } from '../../core/api';
import { AuthService } from '../../core/auth/auth.service';
import { ALL_ROLES, AdminUserDetail, RoleName } from '../../core/models';
import { AdminUsersApi } from '../../core/services/backoffice.api';
import { RefreshBus } from '../../core/services/live-counters.service';
import { NotifyService } from '../../core/ui/notify.service';
import { ApiDatePipe, FullNamePipe, ImageSrcPipe, InitialsPipe, LabelPipe, RelativeTimePipe } from '../../shared/pipes';
import { BadgeComponent, IconComponent, ModalComponent, SecretComponent } from '../../shared/ui';
import { UserPlanCardComponent } from './user-plan-card';
import { GeoFieldsComponent } from '../../shared/geo-fields';
import { GeoLocation } from '../../core/services/geo.api';

@Component({
  selector: 'app-user-detail-page',
  imports: [
    GeoFieldsComponent,
    ReactiveFormsModule,
    RouterLink,
    IconComponent,
    BadgeComponent,
    ModalComponent,
    SecretComponent,
    ApiDatePipe,
    RelativeTimePipe,
    LabelPipe,
    FullNamePipe,
    InitialsPipe,
    ImageSrcPipe,
    UserPlanCardComponent,
  ],
  template: `
    <div class="page">
      <div>
        <a class="back-link" routerLink="/usuarios" queryParamsHandling="preserve">
          @if (embedded()) { <app-icon name="x" [size]="16" /> Cerrar <kbd>Esc</kbd> } @else { <app-icon name="back" [size]="16" /> Volver a usuarios }
        </a>
        @if (user(); as u) {
          <div class="page-header">
            <div class="row" style="gap: 14px">
              <span class="avatar avatar-lg">{{ (u | fullName) | initials }}@if (u.image | imageSrc; as src) { <img [src]="src" alt="" (error)="$any($event.target).style.display = 'none'" /> }</span>
              <div>
                <h1>{{ u | fullName }} @if (isMe()) { <span class="muted small">(tú)</span> }</h1>
                <div class="row row-wrap" style="margin-top: 6px">
                  <span class="muted">{{ u.email }}</span>
                  <app-badge [tone]="u.isActive ? 'success' : 'danger'" [text]="u.isActive ? 'Activo' : 'Bloqueado'" />
                  @if (u.mustChangePassword) { <app-badge tone="warning" text="Contraseña temporal" /> }
                </div>
              </div>
            </div>
          </div>
        }
      </div>

      @if (error()) {
        <div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div>
      }

      @if (user(); as u) {
        @if (!u.isActive) {
          <div class="alert alert-warning">
            <app-icon name="lock" />
            <span>Cuenta bloqueada{{ u.disabledAt ? ' el ' + (u.disabledAt | apiDate) : '' }}
              @if (u.disabledReason) { · Motivo: “{{ u.disabledReason }}” }</span>
          </div>
        }

        <div class="detail-grid">
          <div class="stack">
            <app-user-plan-card [userId]="u.userId" [userName]="(u | fullName)" />

            <div class="card">
              <div class="card-header"><h3>Datos básicos</h3></div>
              <form class="card-body form-grid" [formGroup]="form" (ngSubmit)="save()">
                <label class="field"><span>Nombre *</span><input type="text" formControlName="firstName" /></label>
                <label class="field"><span>Apellido</span><input type="text" formControlName="lastName" /></label>
                <label class="field full"><span>Correo *</span><input type="email" formControlName="email" /></label>
                <label class="field"><span>Documento</span><input type="text" formControlName="dni" /></label>
                <app-geo-fields [value]="location()" (valueChange)="location.set($event); geoDirty.set(true)" />
                @if (u.country && !u.countryCode) {
                  <p class="hint full">País guardado en texto: “{{ u.country }}”. Elígelo de la lista para completarlo.</p>
                }
                <label class="field"><span>Dirección</span><input type="text" formControlName="address" /></label>
                <label class="field"><span>Categoría</span><input type="text" formControlName="category" /></label>
                <div class="full row">
                  <span class="grow"></span>
                  <button class="btn btn-ghost" type="button" [disabled]="(form.pristine && !geoDirty()) || busy()" (click)="resetForm(u)">Descartar</button>
                  <button class="btn btn-primary" type="submit" [disabled]="(form.pristine && !geoDirty()) || form.invalid || busy()">Guardar cambios</button>
                </div>
              </form>
            </div>

            <div class="card">
              <div class="card-header"><h3>Datos personales y deportivos</h3></div>
              <div class="card-body">
                <dl class="kv">
                  <dt>Documento</dt><dd>{{ u.documentType ? u.documentType + ' ' : '' }}{{ u.dni || '—' }}</dd>
                  <dt>Nacimiento</dt><dd>{{ u.birthDate ? (u.birthDate | apiDate: 'date') + ' (' + age(u.birthDate) + ' años)' : '—' }}</dd>
                  <dt>Sexo</dt><dd>{{ u.gender || '—' }}</dd>
                  <dt>Teléfono</dt><dd>{{ u.phone || '—' }}</dd>
                  <dt>Emergencia</dt><dd>{{ u.emergencyContactName ? u.emergencyContactName + (u.emergencyContactPhone ? ' · ' + u.emergencyContactPhone : '') : '—' }}</dd>
                  <dt>En la boccia desde</dt><dd>{{ u.seniority ? (u.seniority | apiDate: 'date') + ' (' + age(u.seniority) + ' años)' : '—' }}</dd>
                  <dt>Mano dominante</dt><dd>{{ u.dominantHand || '—' }}</dd>
                  <dt>Asistente</dt><dd>{{ u.sportAssistant || '—' }}</dd>
                  <dt>Club o liga</dt><dd>{{ u.club || '—' }}</dd>
                </dl>
              </div>
            </div>

            <div class="card">
              <div class="card-header"><h3>Tallas y medidas</h3></div>
              <div class="card-body">
                <dl class="kv">
                  <dt>Camiseta</dt><dd>{{ u.shirtSize || '—' }}</dd>
                  <dt>Chaqueta</dt><dd>{{ u.jacketSize || '—' }}</dd>
                  <dt>Pantalón</dt><dd>{{ u.pantsSize || '—' }}</dd>
                  <dt>Calzado</dt><dd>{{ u.shoeSize || '—' }}</dd>
                  <dt>Estatura</dt><dd>{{ u.heightCm ? u.heightCm + ' cm' : '—' }}</dd>
                  <dt>Peso</dt><dd>{{ u.weightKg ? u.weightKg + ' kg' : '—' }}</dd>
                  <dt>Observaciones</dt><dd>{{ u.sizeNotes || '—' }}</dd>
                </dl>
              </div>
            </div>

            <div class="card">
              <div class="card-header"><h3>Actividad</h3></div>
              <div class="card-body">
                <dl class="kv">
                  <dt>Último acceso</dt><dd>{{ u.lastLoginAt ? (u.lastLoginAt | apiDate) + ' (' + (u.lastLoginAt | relative) + ')' : 'Nunca' }}</dd>
                  <dt>Sesiones abiertas</dt><dd>{{ u.activeSessions }}</dd>
                  <dt>Equipos</dt><dd>{{ u.teamsCount }}</dd>
                  <dt>Creado</dt><dd>{{ u.createdAt | apiDate }}</dd>
                  <dt>Actualizado</dt><dd>{{ u.updatedAt | apiDate }}</dd>
                </dl>
              </div>
            </div>
          </div>

          <aside class="card">
            <div class="side-section">
              <h3>Roles</h3>
              @for (r of allRoles; track r) {
                <label class="check">
                  <input type="checkbox" [checked]="roles().includes(r)" (change)="toggleRole(r)"
                    [disabled]="busy() || (isMe() && r === 'Admin')" />
                  {{ r | label }}
                </label>
              }
              @if (isMe()) { <small class="hint">No puedes quitarte el rol Administrador.</small> }
              <small class="hint">Se aplica cuando el usuario renueve su sesión (máx. 15 min).</small>
              <button class="btn btn-primary btn-sm" [disabled]="!rolesChanged() || !roles().length || busy()" (click)="saveRoles()">
                Guardar roles
              </button>
            </div>

            <div class="side-section">
              <h3>Contraseña</h3>
              <button class="btn btn-ghost btn-sm" [disabled]="busy() || !u.isActive" (click)="sendCode()">
                <app-icon name="mail" [size]="16" /> Enviar código de restablecimiento
              </button>
              <button class="btn btn-ghost btn-sm" [disabled]="busy() || !u.isActive" (click)="temporary()">
                <app-icon name="key" [size]="16" /> Generar contraseña temporal
              </button>
              <small class="hint">El código lo usa el usuario para cambiarla él mismo. La temporal cierra sus sesiones.</small>
            </div>

            <div class="side-section">
              <h3>Acceso</h3>
              <button class="btn btn-ghost btn-sm" [disabled]="busy() || !u.activeSessions" (click)="revokeSessions()">
                <app-icon name="logout" [size]="16" /> Cerrar sesiones ({{ u.activeSessions }})
              </button>
              @if (u.isActive) {
                <button class="btn btn-danger-ghost btn-sm" [disabled]="busy() || isMe()" (click)="block()">
                  <app-icon name="lock" [size]="16" /> Bloquear cuenta
                </button>
                @if (isMe()) { <small class="hint">No puedes bloquear tu propia cuenta.</small> }
              } @else {
                <button class="btn btn-primary btn-sm" [disabled]="busy()" (click)="unblock()">
                  <app-icon name="unlock" [size]="16" /> Reactivar cuenta
                </button>
              }
            </div>
          </aside>
        </div>
      } @else if (!error()) {
        <div class="loading-row"><span class="spinner"></span> Cargando usuario…</div>
      }
    </div>

    @if (tempPassword(); as pwd) {
      <app-modal title="Contraseña temporal generada" (closed)="tempPassword.set(null)">
        <p>Se cerraron las sesiones de {{ user() | fullName }}. Comparte esta contraseña:</p>
        <app-secret [value]="pwd" />
        <ng-container modal-actions><button class="btn btn-primary" (click)="tempPassword.set(null)">Listo</button></ng-container>
      </app-modal>
    }
  `,
})
export class UserDetailPage {
  private readonly api = inject(AdminUsersApi);
  private readonly notify = inject(NotifyService);
  private readonly auth = inject(AuthService);
  private readonly bus = inject(RefreshBus);

  readonly id = input.required<string>();
  /** true cuando se muestra al lado de la bandeja (pantallas anchas). */
  readonly embedded = input(false);

  protected readonly allRoles = ALL_ROLES;
  protected readonly user = signal<AdminUserDetail | null>(null);
  protected readonly error = signal<string | null>(null);
  protected readonly busy = signal(false);
  protected readonly roles = signal<RoleName[]>([]);
  protected readonly tempPassword = signal<string | null>(null);
  protected readonly isMe = computed(() => this.user()?.userId === this.auth.userId());
  protected readonly rolesChanged = computed(() => {
    const current = [...(this.user()?.roles ?? [])].sort().join();
    return current !== [...this.roles()].sort().join();
  });

  protected readonly form = inject(FormBuilder).nonNullable.group({
    firstName: ['', [Validators.required, Validators.maxLength(100)]],
    lastName: ['', Validators.maxLength(100)],
    email: ['', [Validators.required, Validators.email, Validators.maxLength(150)]],
    dni: ['', Validators.maxLength(30)],
    address: ['', Validators.maxLength(200)],
    country: ['', Validators.maxLength(100)],
    category: ['', Validators.maxLength(50)],
  });

  /** Ubicación con el catálogo (ISO 3166 + DIVIPOLA); va fuera del formulario. */
  protected readonly location = signal<GeoLocation | null>(null);
  protected readonly geoDirty = signal(false);

  ngOnInit(): void {
    this.api.get(this.id()).subscribe({
      next: (u) => this.apply(u),
      error: (err) => this.error.set(errorMessage(err)),
    });
  }

  resetForm(u: AdminUserDetail): void {
    this.form.reset({
      firstName: u.firstName ?? '',
      lastName: u.lastName ?? '',
      email: u.email ?? '',
      dni: u.dni ?? '',
      address: u.address ?? '',
      country: u.country ?? '',
      category: u.category ?? '',
    });
    this.location.set({
      countryCode: u.countryCode ?? null,
      subdivisionCode: u.subdivisionCode ?? null,
      municipalityCode: u.municipalityCode ?? null,
      city: u.city ?? null,
    });
    this.geoDirty.set(false);
  }

  save(): void {
    const v = this.form.getRawValue();
    const nullIfEmpty = (s: string) => s.trim() || null;
    this.run(
      this.api.update(this.id(), {
        firstName: v.firstName.trim(),
        lastName: nullIfEmpty(v.lastName),
        email: v.email.trim(),
        dni: nullIfEmpty(v.dni),
        address: nullIfEmpty(v.address),
        country: this.location()?.countryName ?? nullIfEmpty(v.country),
        countryCode: this.location()?.countryCode ?? '',
        subdivisionCode: this.location()?.subdivisionCode ?? '',
        municipalityCode: this.location()?.municipalityCode ?? '',
        city: this.location()?.city ?? '',
        category: nullIfEmpty(v.category),
      }),
      'Datos actualizados.',
    );
  }

  toggleRole(role: RoleName): void {
    this.roles.update((list) => (list.includes(role) ? list.filter((r) => r !== role) : [...list, role]));
  }

  saveRoles(): void {
    this.run(this.api.setRoles(this.id(), this.roles()), 'Roles actualizados.');
  }

  async block(): Promise<void> {
    const { ok, text } = await this.notify.confirm({
      title: 'Bloquear cuenta',
      message: 'El usuario no podrá iniciar sesión, se cerrarán todas sus sesiones y recibirá un correo.',
      confirmText: 'Bloquear',
      danger: true,
      input: { label: 'Motivo', placeholder: 'Ej.: solicitud del titular, uso indebido…', required: true },
    });
    if (ok) this.run(this.api.setStatus(this.id(), false, text), 'Cuenta bloqueada.');
  }

  async unblock(): Promise<void> {
    const { ok } = await this.notify.confirm({
      title: 'Reactivar cuenta',
      message: 'El usuario podrá volver a iniciar sesión.',
      confirmText: 'Reactivar',
    });
    if (ok) this.run(this.api.setStatus(this.id(), true), 'Cuenta reactivada.');
  }

  async sendCode(): Promise<void> {
    const { ok } = await this.notify.confirm({
      title: 'Enviar código de restablecimiento',
      message: `Se enviará un código a ${this.user()?.email} para que el usuario cree una contraseña nueva.`,
      confirmText: 'Enviar código',
    });
    if (!ok) return;
    this.busy.set(true);
    this.api.sendResetCode(this.id()).subscribe({
      next: (msg) => {
        this.busy.set(false);
        this.notify.success(msg || 'Código enviado.');
      },
      error: (err) => {
        this.busy.set(false);
        this.notify.error(errorMessage(err));
      },
    });
  }

  async temporary(): Promise<void> {
    const { ok } = await this.notify.confirm({
      title: 'Generar contraseña temporal',
      message: 'Se reemplaza la contraseña actual, se cierran todas sus sesiones y deberá cambiarla al ingresar.',
      confirmText: 'Generar',
      danger: true,
    });
    if (!ok) return;
    this.busy.set(true);
    this.api.temporaryPassword(this.id()).subscribe({
      next: (r) => {
        this.busy.set(false);
        this.tempPassword.set(r.temporaryPassword);
        this.reload();
      },
      error: (err) => {
        this.busy.set(false);
        this.notify.error(errorMessage(err));
      },
    });
  }

  async revokeSessions(): Promise<void> {
    const { ok } = await this.notify.confirm({
      title: 'Cerrar sesiones',
      message: 'El usuario deberá iniciar sesión de nuevo en todos sus dispositivos.',
      confirmText: 'Cerrar sesiones',
    });
    if (!ok) return;
    this.busy.set(true);
    this.api.revokeSessions(this.id()).subscribe({
      next: (msg) => {
        this.busy.set(false);
        this.notify.success(msg || 'Sesiones cerradas.');
        this.reload();
      },
      error: (err) => {
        this.busy.set(false);
        this.notify.error(errorMessage(err));
      },
    });
  }

  private reload(): void {
    this.api.get(this.id()).subscribe({ next: (u) => this.apply(u), error: () => undefined });
  }

  /** Años cumplidos desde una fecha (edad o años de práctica). */
  protected age(iso: string): number {
    const d = new Date(iso);
    const now = new Date();
    let years = now.getFullYear() - d.getFullYear();
    if (now.getMonth() < d.getMonth() || (now.getMonth() === d.getMonth() && now.getDate() < d.getDate())) years--;
    return Math.max(0, years);
  }

  private apply(u: AdminUserDetail): void {
    this.user.set(u);
    this.roles.set([...u.roles]);
    this.resetForm(u);
  }

  private run(call: Observable<AdminUserDetail>, success: string): void {
    this.busy.set(true);
    call.subscribe({
      next: (u) => {
        this.apply(u);
        this.busy.set(false);
        this.notify.success(success);
        this.bus.bump('users');
      },
      error: (err) => {
        this.busy.set(false);
        this.notify.error(errorMessage(err));
      },
    });
  }
}
