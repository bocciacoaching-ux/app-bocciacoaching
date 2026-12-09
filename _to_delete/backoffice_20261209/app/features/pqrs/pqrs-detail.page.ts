import { Component, computed, inject, input, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { Observable } from 'rxjs';
import { errorMessage } from '../../core/api';
import { label } from '../../core/labels';
import { PQRS_TRANSITIONS, PqrsDetail, PqrsEvent, PqrsStatus } from '../../core/models';
import { PqrsApi } from '../../core/services/backoffice.api';
import { NotifyService } from '../../core/ui/notify.service';
import { AssignControlComponent } from '../../shared/assign-control';
import { ApiDatePipe, LabelPipe, RelativeTimePipe } from '../../shared/pipes';
import { BadgeComponent, IconComponent } from '../../shared/ui';
import { DueComponent } from './due.component';

type ComposerMode = 'internal' | 'comment' | 'respond';

@Component({
  selector: 'app-pqrs-detail-page',
  imports: [
    FormsModule,
    RouterLink,
    IconComponent,
    BadgeComponent,
    AssignControlComponent,
    DueComponent,
    ApiDatePipe,
    LabelPipe,
    RelativeTimePipe,
  ],
  template: `
    <div class="page">
      <div>
        <a class="back-link" routerLink="/pqrs"><app-icon name="back" [size]="16" /> Volver a PQRS</a>
        @if (pqrs(); as p) {
          <div class="page-header">
            <div>
              <div class="row row-wrap">
                <span class="mono muted">{{ p.filingNumber }}</span>
                <app-badge [value]="p.type" />
                <app-badge [value]="p.status" />
                @if (p.isOverdue) { <app-badge tone="danger" text="Vencida" /> }
              </div>
              <h1 style="margin-top: 6px">{{ p.subject }}</h1>
            </div>
          </div>
        }
      </div>

      @if (error()) {
        <div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div>
      }

      @if (pqrs(); as p) {
        <div class="detail-grid">
          <div class="card">
            <div class="card-body stack">
              <div>
                <h3>Descripción del solicitante</h3>
                <p class="pre" style="margin-top: 8px">{{ p.description }}</p>
              </div>
              @if (p.response) {
                <div class="alert alert-info" style="flex-direction: column; gap: 4px">
                  <strong>Respuesta oficial · {{ p.respondedAt | apiDate }}</strong>
                  <span class="pre">{{ p.response }}</span>
                </div>
              }
            </div>

            <div class="card-header"><h3>Historial</h3><span class="muted small">{{ p.events.length }} eventos</span></div>
            <div class="card-body">
              <div class="thread">
                @for (e of p.events; track e.pqrsEventId) {
                  @if (isSystem(e)) {
                    <div class="msg msg-system">
                      {{ systemText(e) }} · {{ e.createdAt | apiDate: 'short' }}
                      @if (e.message) { <div class="pre">“{{ e.message }}”</div> }
                    </div>
                  } @else {
                    <div class="msg" [class.msg-requester]="e.isFromRequester" [class.msg-internal]="e.isInternal"
                      [class.msg-staff]="!e.isFromRequester && !e.isInternal">
                      <div class="msg-head">
                        <strong>{{ e.authorName || (e.isFromRequester ? 'Solicitante' : 'Equipo') }}</strong>
                        <app-badge [tone]="e.isInternal ? 'warning' : e.type === 'Responded' ? 'success' : 'neutral'" [text]="e.type | label" />
                        <span [title]="e.createdAt | apiDate">{{ e.createdAt | relative }}</span>
                      </div>
                      <div class="msg-body">{{ e.message }}</div>
                    </div>
                  }
                }
              </div>
            </div>

            @if (p.status !== 'Cerrada') {
              <div class="composer" [class.internal]="mode() === 'internal'">
                <div class="row row-wrap">
                  <div class="segmented" role="tablist">
                    <button type="button" [class.active]="mode() === 'internal'" (click)="mode.set('internal')">Nota interna</button>
                    <button type="button" [class.active]="mode() === 'comment'" (click)="mode.set('comment')">Comentario al solicitante</button>
                    @if (canRespond()) {
                      <button type="button" [class.active]="mode() === 'respond'" (click)="mode.set('respond')">Respuesta oficial</button>
                    }
                  </div>
                </div>
                <textarea rows="4" [ngModel]="text()" (ngModelChange)="text.set($event)" [placeholder]="placeholder()"></textarea>
                <div class="row">
                  <small class="hint grow">{{ modeHint() }}</small>
                  <button class="btn btn-primary" [disabled]="busy() || text().trim().length < minLength()" (click)="send()">
                    @if (busy()) { <span class="spinner"></span> } @else { <app-icon name="send" [size]="16" /> }
                    {{ mode() === 'respond' ? 'Enviar respuesta' : mode() === 'internal' ? 'Guardar nota' : 'Enviar comentario' }}
                  </button>
                </div>
              </div>
            }
          </div>

          <aside class="card">
            <div class="side-section">
              <h3>Plazo</h3>
              @if (p.businessDaysRemaining !== null && p.businessDaysRemaining !== undefined) {
                <app-due [item]="p" />
              } @else {
                <span class="muted">{{ p.status === 'Cerrada' ? 'Cerrada' : 'Respondida' }} · vencía el {{ p.dueDate | apiDate: 'date' }}</span>
              }
            </div>
            <div class="side-section">
              <h3>Responsable</h3>
              <app-assign-control [assignedToId]="p.assignedToId" [assignedToName]="p.assignedToName"
                [disabled]="busy()" (assign)="assign($event)" />
              @if (p.status === 'Radicada') { <small class="hint">Al asignarla pasa a “En trámite”.</small> }
            </div>
            <div class="side-section">
              <h3>Estado</h3>
              <div class="row row-wrap">
                @for (s of transitions(); track s) {
                  <button class="btn btn-sm" [class.btn-ghost]="s !== 'Cerrada'" [class.btn-danger-ghost]="s === 'Cerrada'"
                    [disabled]="busy()" (click)="changeStatus(s)">
                    {{ s === 'EnTramite' && (p.status === 'Cerrada' || p.status === 'Respondida') ? 'Reabrir' : 'Pasar a ' + (s | label) }}
                  </button>
                }
              </div>
            </div>
            <div class="side-section">
              <h3>Solicitante</h3>
              <dl class="kv">
                <dt>Nombre</dt><dd>{{ p.requesterName || '—' }}</dd>
                <dt>Correo</dt><dd>@if (p.requesterEmail) { <a [href]="'mailto:' + p.requesterEmail">{{ p.requesterEmail }}</a> } @else { — }</dd>
              </dl>
            </div>
            <div class="side-section">
              <h3>Fechas</h3>
              <dl class="kv">
                <dt>Radicada</dt><dd>{{ p.createdAt | apiDate }}</dd>
                <dt>Vence</dt><dd>{{ p.dueDate | apiDate: 'date' }}</dd>
                <dt>Respondida</dt><dd>{{ p.respondedAt | apiDate }}</dd>
                <dt>Cerrada</dt><dd>{{ p.closedAt | apiDate }}</dd>
              </dl>
            </div>
          </aside>
        </div>
      } @else if (!error()) {
        <div class="loading-row"><span class="spinner"></span> Cargando PQRS…</div>
      }
    </div>
  `,
})
export class PqrsDetailPage {
  private readonly api = inject(PqrsApi);
  private readonly notify = inject(NotifyService);

  readonly id = input.required<string>();

  protected readonly pqrs = signal<PqrsDetail | null>(null);
  protected readonly error = signal<string | null>(null);
  protected readonly busy = signal(false);
  protected readonly mode = signal<ComposerMode>('internal');
  protected readonly text = signal('');

  protected readonly canRespond = computed(() => ['Radicada', 'EnTramite'].includes(this.pqrs()?.status ?? ''));
  protected readonly transitions = computed(() => (this.pqrs() ? PQRS_TRANSITIONS[this.pqrs()!.status] : []));
  protected readonly minLength = computed(() => (this.mode() === 'respond' ? 10 : 2));
  protected readonly placeholder = computed(
    () =>
      ({
        internal: 'Solo visible para el equipo…',
        comment: 'El solicitante lo verá en la app…',
        respond: 'Respuesta formal a la PQRS (mínimo 10 caracteres)…',
      })[this.mode()],
  );
  protected readonly modeHint = computed(
    () =>
      ({
        internal: 'Las notas internas no las ve el solicitante.',
        comment: 'Visible para el solicitante. No cambia el estado.',
        respond: 'La PQRS queda “Respondida” y la respuesta se envía por correo al solicitante.',
      })[this.mode()],
  );

  ngOnInit(): void {
    this.load();
  }

  load(): void {
    this.api.get(this.id()).subscribe({
      next: (p) => this.pqrs.set(p),
      error: (err) => this.error.set(errorMessage(err)),
    });
  }

  isSystem(e: PqrsEvent): boolean {
    return e.type === 'Created' || e.type === 'StatusChanged' || e.type === 'Assigned';
  }

  systemText(e: PqrsEvent): string {
    const who = e.authorName ? `${e.authorName}: ` : '';
    if (e.type === 'Created') return `${who}radicó la PQRS`;
    if (e.type === 'Assigned') return `${who}cambió el responsable`;
    return `${who}${label(e.fromStatus)} → ${label(e.toStatus)}`;
  }

  send(): void {
    const id = this.id();
    const message = this.text().trim();
    const mode = this.mode();
    const call =
      mode === 'respond' ? this.api.respond(id, message) : this.api.comment(id, message, mode === 'internal');
    this.run(call, mode === 'respond' ? 'Respuesta enviada al solicitante.' : 'Mensaje guardado.', () => {
      this.text.set('');
      if (mode === 'respond') this.mode.set('internal');
    });
  }

  assign(userId: string | null): void {
    this.run(this.api.assign(this.id(), userId), userId ? 'PQRS asignada.' : 'Asignación retirada.');
  }

  async changeStatus(status: PqrsStatus): Promise<void> {
    const reopening = status === 'EnTramite' && ['Cerrada', 'Respondida'].includes(this.pqrs()?.status ?? '');
    const { ok, text } = await this.notify.confirm({
      title: reopening ? 'Reabrir PQRS' : `Pasar a ${label(status)}`,
      message: 'Se notificará al solicitante por correo.',
      confirmText: reopening ? 'Reabrir' : 'Cambiar estado',
      danger: status === 'Cerrada',
      input: { label: 'Mensaje para el solicitante (opcional)', multiline: true },
    });
    if (!ok) return;
    this.run(this.api.changeStatus(this.id(), status, text), 'Estado actualizado.');
  }

  private run(call: Observable<PqrsDetail>, success: string, after?: () => void): void {
    this.busy.set(true);
    call.subscribe({
      next: (p) => {
        this.pqrs.set(p);
        this.busy.set(false);
        this.notify.success(success);
        after?.();
      },
      error: (err) => {
        this.busy.set(false);
        this.notify.error(errorMessage(err));
      },
    });
  }
}
