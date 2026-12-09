import { CurrencyPipe } from '@angular/common';
import { Component, computed, inject, signal } from '@angular/core';
import { FormBuilder, ReactiveFormsModule, Validators } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { errorMessage } from '../../core/api';
import { FeatureDefinition, SubscriptionType, SubscriptionTypeInput, parsePlanFeatures, pendingFeatures } from '../../core/models';
import { FeaturesApi, PlansApi } from '../../core/services/backoffice.api';
import { NotifyService } from '../../core/ui/notify.service';
import { BadgeComponent, IconComponent, ModalComponent } from '../../shared/ui';

@Component({
  selector: 'app-plans-page',
  imports: [ReactiveFormsModule, RouterLink, CurrencyPipe, IconComponent, BadgeComponent, ModalComponent],
  styleUrl: './plans.page.scss',
  template: `
    <div class="page">
      <div class="page-header">
        <div>
          <h1>Planes de suscripción</h1>
          <p>Precios y límites que ven los entrenadores en la app.</p>
        </div>
        <button class="btn btn-primary" (click)="openForm(null)"><app-icon name="plus" [size]="16" /> Nuevo plan</button>
      </div>

      @if (error()) {
        <div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div>
      } @else if (loading() && !plans().length) {
        <div class="loading-row"><span class="spinner"></span> Cargando planes…</div>
      } @else if (!plans().length) {
        <div class="card empty"><app-icon name="card" [size]="36" /><strong>No hay planes configurados</strong></div>
      }

      <div class="plans">
        @for (p of plans(); track p.subscriptionTypeId) {
          <article class="card plan">
            <header>
              <div class="row"><h2 class="grow">{{ p.name }}</h2>@if (p.isDefault) { <app-badge tone="primary" text="Por defecto" /> }</div>
              <p class="muted">{{ p.description || 'Sin descripción' }}</p>
            </header>
            <div class="price">
              <strong>{{ p.monthlyPrice | currency: 'USD' : 'symbol' : '1.2-2' }}</strong><span class="muted">/ mes</span>
              @if (p.annualPrice) { <div class="muted small">{{ p.annualPrice | currency: 'USD' : 'symbol' : '1.2-2' }} / año</div> }
            </div>
            <ul>
              <li><span>Equipos</span><strong>{{ p.teamLimit ?? 'Ilimitados' }}</strong></li>
              <li><span>Atletas por equipo</span><strong>{{ p.athleteLimit ?? 'Ilimitados' }}</strong></li>
              <li><span>Evaluaciones / mes</span><strong>{{ p.monthlyEvaluationLimit ?? 'Ilimitadas' }}</strong></li>
              <li><span>Estadísticas avanzadas</span><strong>{{ p.hasAdvancedStatistics ? 'Sí' : 'No' }}</strong></li>
              <li><span>Chat premium</span><strong>{{ p.hasPremiumChat ? 'Sí' : 'No' }}</strong></li>
              <li>
                <span>Funcionalidades</span>
                <strong>{{ featureSummary(p) }}</strong>
              </li>
            </ul>
            @if (pendingCount(p); as n) {
              <button type="button" class="pending-note" (click)="openForm(p)"
                title="Funcionalidades agregadas a la app después de la última vez que se guardó este plan">
                <app-icon name="alert" [size]="14" />
                {{ n }} {{ n === 1 ? 'funcionalidad nueva' : 'funcionalidades nuevas' }} sin revisar
              </button>
            }
            <footer class="row">
              <a class="btn btn-ghost btn-sm" routerLink="/usuarios" [queryParams]="{ planId: p.subscriptionTypeId }"
                title="Usuarios con este plan asignado"><app-icon name="users" [size]="14" /> Usuarios</a>
              <button class="btn btn-ghost btn-sm grow" (click)="openForm(p)"><app-icon name="edit" [size]="14" /> Editar</button>
              <button class="btn btn-danger-ghost btn-sm" [disabled]="p.isDefault" (click)="remove(p)"
                [title]="p.isDefault ? 'El plan por defecto no se puede eliminar' : 'Eliminar'" aria-label="Eliminar">
                <app-icon name="trash" [size]="14" />
              </button>
            </footer>
          </article>
        }
      </div>

      <p class="hint"><app-icon name="note" [size]="14" /> El listado de suscripciones de usuarios y sus estadísticas aún no
        están disponibles en la API (<code>/api/Subscription/admin/all</code> y <code>/admin/statistics</code> responden vacío).</p>
    </div>

    @if (showForm()) {
      <app-modal [title]="editing() ? 'Editar plan' : 'Nuevo plan'" [wide]="true" (closed)="showForm.set(false)">
        <form class="form-grid" id="plan-form" [formGroup]="form" (ngSubmit)="save()">
          <label class="field"><span>Nombre *</span><input type="text" formControlName="name" /></label>
          <span></span>
          <label class="field full"><span>Descripción</span><textarea rows="2" formControlName="description"></textarea></label>
          <label class="field"><span>Precio mensual (USD) *</span><input type="number" min="0" step="0.01" formControlName="monthlyPrice" /></label>
          <label class="field"><span>Precio anual (USD)</span><input type="number" min="0" step="0.01" formControlName="annualPrice" /></label>
          <label class="field"><span>Límite de equipos</span><input type="number" min="0" formControlName="teamLimit" placeholder="Vacío = ilimitado" /></label>
          <label class="field"><span>Atletas por equipo</span><input type="number" min="0" formControlName="athleteLimit" placeholder="Vacío = ilimitado" /></label>
          <label class="field"><span>Evaluaciones por mes</span><input type="number" min="0" formControlName="monthlyEvaluationLimit" placeholder="Vacío = ilimitado" /></label>
          <span></span>
          <label class="check"><input type="checkbox" formControlName="hasAdvancedStatistics" /> Estadísticas avanzadas</label>
          <label class="check"><input type="checkbox" formControlName="hasPremiumChat" /> Chat premium</label>
        </form>

        <section class="features">
          <div class="row">
            <h3 class="grow">Funcionalidades del plan</h3>
            <button class="btn btn-ghost btn-sm" type="button" (click)="selectAll(true)">Marcar todas</button>
            <button class="btn btn-ghost btn-sm" type="button" (click)="selectAll(false)">Quitar todas</button>
          </div>
          <p class="hint">Las que no marques se verán en la app con un candado como <strong>bloqueadas</strong>. Las
            marcadas como “Fija” siempre están incluidas. Cada funcionalidad que se agregue a la app aparece aquí
            sola, marcada como “Nueva”.</p>
          @if (pendingKeys().size) {
            <div class="alert alert-warning"><app-icon name="alert" [size]="16" /> Hay {{ pendingKeys().size }}
              {{ pendingKeys().size === 1 ? 'funcionalidad nueva' : 'funcionalidades nuevas' }} desde la última vez que se
              guardó este plan. Mientras no lo guardes siguen habilitadas; desmarca las que quieras bloquear y guarda.</div>
          }
          @if (wasUnconfigured()) {
            <div class="alert alert-info"><app-icon name="note" [size]="16" /> Este plan aún no tenía funcionalidades
              configuradas, así que hoy tiene todo habilitado. Al guardar se aplicará lo que marques aquí.</div>
          }
          @if (catalogError()) {
            <div class="alert alert-error"><app-icon name="alert" [size]="16" /> {{ catalogError() }}</div>
          }
          @for (role of roles(); track role.role) {
            <div class="feature-role">
              <h4>{{ role.label }} <span class="muted small">{{ countSelected(role.features) }} de {{ role.features.length }}</span></h4>
              @for (group of role.groups; track group.name) {
                <div class="feature-group">
                  <span class="feature-group-name">{{ group.name }}</span>
                  @for (f of group.features; track f.key) {
                    <label class="feature-item" [class.core]="f.isCore">
                      <input type="checkbox" [checked]="f.isCore || selected().has(f.key)" [disabled]="f.isCore"
                        (change)="toggleFeature(f.key)" />
                      <span>
                        <strong>{{ f.name }} @if (f.isCore) { <app-badge tone="neutral" text="Fija" /> }
                          @if (isNew(f)) { <app-badge tone="warning" text="Nueva" /> }</strong>
                        <small class="muted">{{ f.description }}</small>
                      </span>
                    </label>
                  }
                </div>
              }
            </div>
          }
        </section>
        <ng-container modal-actions>
          <button class="btn btn-ghost" type="button" (click)="showForm.set(false)">Cancelar</button>
          <button class="btn btn-primary" type="submit" form="plan-form" [disabled]="form.invalid || saving()">
            @if (saving()) { <span class="spinner"></span> } Guardar
          </button>
        </ng-container>
      </app-modal>
    }
  `,
})
export class PlansPage {
  private readonly api = inject(PlansApi);
  private readonly featuresApi = inject(FeaturesApi);
  private readonly notify = inject(NotifyService);

  protected readonly plans = signal<SubscriptionType[]>([]);
  protected readonly loading = signal(false);
  protected readonly error = signal<string | null>(null);
  protected readonly showForm = signal(false);
  protected readonly saving = signal(false);
  protected readonly editing = signal<SubscriptionType | null>(null);

  // ── Funcionalidades por plan ──
  protected readonly catalog = signal<FeatureDefinition[]>([]);
  protected readonly catalogError = signal<string | null>(null);
  protected readonly selected = signal<Set<string>>(new Set());
  protected readonly wasUnconfigured = signal(false);
  /** Nuevas en el catálogo desde que se guardó el plan que se está editando. */
  protected readonly pendingKeys = signal<Set<string>>(new Set());
  /** Revisión más reciente del catálogo (se guarda con el plan). */
  protected readonly catalogRevision = computed(() => Math.max(1, ...this.catalog().map((f) => f.since ?? 1)));
  protected readonly roles = computed(() => {
    const labels: Record<string, string> = { Coach: 'Entrenador', Athlete: 'Deportista' };
    const byRole = new Map<string, FeatureDefinition[]>();
    for (const f of this.catalog()) byRole.set(f.role, [...(byRole.get(f.role) ?? []), f]);
    return [...byRole.entries()].map(([role, features]) => {
      const groups = new Map<string, FeatureDefinition[]>();
      for (const f of features) groups.set(f.group, [...(groups.get(f.group) ?? []), f]);
      return {
        role,
        label: labels[role] ?? role,
        features,
        groups: [...groups.entries()].map(([name, list]) => ({ name, features: list })),
      };
    });
  });

  protected readonly form = inject(FormBuilder).group({
    name: ['', [Validators.required, Validators.maxLength(100)]],
    description: [''],
    monthlyPrice: [0 as number | null, [Validators.required, Validators.min(0)]],
    annualPrice: [null as number | null, Validators.min(0)],
    teamLimit: [null as number | null, Validators.min(0)],
    athleteLimit: [null as number | null, Validators.min(0)],
    monthlyEvaluationLimit: [null as number | null, Validators.min(0)],
    hasAdvancedStatistics: [false],
    hasPremiumChat: [false],
  });

  constructor() {
    this.load();
    this.featuresApi.catalog().subscribe({
      next: (list) => this.catalog.set(list),
      error: (err) => this.catalogError.set(`No se pudo cargar el catálogo de funcionalidades: ${errorMessage(err)}`),
    });
  }

  /** Resumen para la tarjeta del plan. */
  featureSummary(plan: SubscriptionType): string {
    const enabled = parsePlanFeatures(plan.features);
    const optional = this.catalog().filter((f) => !f.isCore);
    if (enabled === null) return 'Todas (sin configurar)';
    if (!optional.length) return `${enabled.length}`;
    const count = optional.filter((f) => enabled.includes(f.key)).length;
    return `${count} de ${optional.length}`;
  }

  pendingCount(plan: SubscriptionType): number {
    return pendingFeatures(plan.features, this.catalog()).length;
  }

  /** "Nueva": pendiente en el plan que se edita, o agregada en la última revisión si el plan es nuevo. */
  isNew(f: FeatureDefinition): boolean {
    if (f.isCore) return false;
    if (this.pendingKeys().has(f.key)) return true;
    return !this.editing() && (f.since ?? 1) > 1 && (f.since ?? 1) === this.catalogRevision();
  }

  countSelected(features: FeatureDefinition[]): number {
    return features.filter((f) => f.isCore || this.selected().has(f.key)).length;
  }

  toggleFeature(key: string): void {
    this.selected.update((set) => {
      const next = new Set(set);
      if (next.has(key)) next.delete(key);
      else next.add(key);
      return next;
    });
  }

  selectAll(value: boolean): void {
    this.selected.set(new Set(value ? this.catalog().filter((f) => !f.isCore).map((f) => f.key) : []));
  }

  load(): void {
    this.loading.set(true);
    this.api.list().subscribe({
      next: (list) => {
        this.plans.set([...list].sort((a, b) => a.monthlyPrice - b.monthlyPrice));
        this.loading.set(false);
      },
      error: (err) => {
        this.error.set(errorMessage(err));
        this.loading.set(false);
      },
    });
  }

  openForm(plan: SubscriptionType | null): void {
    this.editing.set(plan);
    // Plan sin configurar = todo habilitado: se marcan todas para reflejarlo.
    const enabled = plan ? parsePlanFeatures(plan.features) : [];
    this.wasUnconfigured.set(!!plan && enabled === null);
    // Las nuevas sin decidir están habilitadas hoy (la API las deja pasar): se muestran marcadas.
    const pending = plan ? pendingFeatures(plan.features, this.catalog()).map((f) => f.key) : [];
    this.pendingKeys.set(new Set(pending));
    this.selected.set(new Set([...(enabled ?? this.catalog().filter((f) => !f.isCore).map((f) => f.key)), ...pending]));
    this.form.reset({
      name: plan?.name ?? '',
      description: plan?.description ?? '',
      monthlyPrice: plan?.monthlyPrice ?? 0,
      annualPrice: plan?.annualPrice ?? null,
      teamLimit: plan?.teamLimit ?? null,
      athleteLimit: plan?.athleteLimit ?? null,
      monthlyEvaluationLimit: plan?.monthlyEvaluationLimit ?? null,
      hasAdvancedStatistics: plan?.hasAdvancedStatistics ?? false,
      hasPremiumChat: plan?.hasPremiumChat ?? false,
    });
    this.showForm.set(true);
  }

  save(): void {
    if (this.form.invalid) return;
    if (!this.catalog().length) {
      this.notify.error('No se puede guardar sin el catálogo de funcionalidades. Recarga la página.');
      return;
    }
    const v = this.form.getRawValue();
    const num = (x: number | null | undefined) => (x === null || x === undefined || (x as unknown) === '' ? null : Number(x));
    const body: SubscriptionTypeInput = {
      name: (v.name ?? '').trim(),
      description: v.description?.trim() || null,
      monthlyPrice: Number(v.monthlyPrice ?? 0),
      annualPrice: num(v.annualPrice),
      teamLimit: num(v.teamLimit),
      athleteLimit: num(v.athleteLimit),
      monthlyEvaluationLimit: num(v.monthlyEvaluationLimit),
      hasAdvancedStatistics: !!v.hasAdvancedStatistics,
      hasPremiumChat: !!v.hasPremiumChat,
      // Matriz de funcionalidades (docs/FEATURES.md). Las fijas no se guardan.
      features: JSON.stringify({
        version: 1,
        catalogRevision: this.catalogRevision(),
        features: this.catalog()
          .filter((f) => !f.isCore && this.selected().has(f.key))
          .map((f) => f.key)
          .sort(),
      }),
    };
    const editing = this.editing();
    this.saving.set(true);
    (editing ? this.api.update(editing.subscriptionTypeId, body) : this.api.create(body)).subscribe({
      next: () => {
        this.saving.set(false);
        this.showForm.set(false);
        this.notify.success(editing ? 'Plan actualizado.' : 'Plan creado.');
        this.load();
      },
      error: (err) => {
        this.saving.set(false);
        this.notify.error(errorMessage(err));
      },
    });
  }

  async remove(plan: SubscriptionType): Promise<void> {
    const { ok } = await this.notify.confirm({
      title: `Eliminar plan “${plan.name}”`,
      message: 'Los usuarios ya suscritos no se verán afectados de inmediato, pero el plan dejará de ofrecerse.',
      confirmText: 'Eliminar',
      danger: true,
    });
    if (!ok) return;
    this.api.delete(plan.subscriptionTypeId).subscribe({
      next: () => {
        this.notify.success('Plan eliminado.');
        this.load();
      },
      error: (err) => this.notify.error(errorMessage(err)),
    });
  }
}
