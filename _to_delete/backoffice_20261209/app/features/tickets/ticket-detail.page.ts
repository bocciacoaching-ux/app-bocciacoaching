import { Component, computed, inject, input, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { Observable } from 'rxjs';
import { errorMessage } from '../../core/api';
import { label } from '../../core/labels';
import {
  TICKET_PRIORITIES,
  TICKET_STATUSES,
  TicketAttachment,
  TicketAttachmentUpload,
  TicketDetail,
  TicketPriority,
  TicketStatus,
} from '../../core/models';
import { TicketsApi } from '../../core/services/backoffice.api';
import { NotifyService } from '../../core/ui/notify.service';
import { AssignControlComponent } from '../../shared/assign-control';
import { ApiDatePipe, LabelPipe, RelativeTimePipe } from '../../shared/pipes';
import { BadgeComponent, IconComponent } from '../../shared/ui';
import { TicketAttachmentsComponent } from './ticket-attachments';

const MAX_IMAGES = 5;
const MAX_IMAGE_BYTES = 3 * 1024 * 1024;
const IMAGE_TYPES = ['image/png', 'image/jpeg', 'image/webp'];

interface PendingImage extends TicketAttachmentUpload {
  size: number;
}

@Component({
  selector: 'app-ticket-detail-page',
  imports: [
    FormsModule,
    RouterLink,
    IconComponent,
    BadgeComponent,
    AssignControlComponent,
    TicketAttachmentsComponent,
    ApiDatePipe,
    LabelPipe,
    RelativeTimePipe,
  ],
  template: `
    <div class="page">
      <div>
        <a class="back-link" routerLink="/tickets"><app-icon name="back" [size]="16" /> Volver a tickets</a>
        @if (ticket(); as t) {
          <div class="page-header">
            <div>
              <div class="row row-wrap">
                <span class="mono muted">{{ t.ticketNumber }}</span>
                <app-badge [value]="t.status" />
                <app-badge [value]="t.priority" />
                <app-badge tone="neutral" [text]="t.category | label" />
                @if (t.isOverdue && !closedLike()) { <app-badge tone="danger" text="SLA vencido" /> }
              </div>
              <h1 style="margin-top: 6px">{{ t.subject }}</h1>
            </div>
          </div>
        }
      </div>

      @if (error()) {
        <div class="alert alert-error"><app-icon name="alert" /> {{ error() }}</div>
      }

      @if (ticket(); as t) {
        <div class="detail-grid">
          <div class="card">
            <div class="card-header">
              <h3>Conversación</h3>
              <span class="muted small">
                {{ t.messages.length + 1 }} mensajes
                @if (t.attachments?.length) { · <app-icon name="image" [size]="13" /> {{ t.attachments!.length }} imágenes }
              </span>
            </div>
            <div class="card-body">
              <div class="thread">
                <div class="msg msg-requester">
                  <div class="msg-head">
                    <strong>{{ t.requesterName || 'Usuario' }}</strong>
                    <app-badge tone="neutral" text="Solicitud inicial" />
                    <span [title]="t.createdAt | apiDate">{{ t.createdAt | relative }}</span>
                  </div>
                  <div class="msg-body">{{ t.description }}</div>
                  <app-ticket-attachments [ticketId]="t.ticketId" [attachments]="initialAttachments()" />
                </div>
                @for (m of t.messages; track m.ticketMessageId) {
                  @if (m.isSystem) {
                    <div class="msg msg-system">{{ m.body }} · {{ m.createdAt | apiDate: 'short' }}</div>
                  } @else {
                    <div class="msg" [class.msg-requester]="m.isFromRequester" [class.msg-internal]="m.isInternal"
                      [class.msg-staff]="!m.isFromRequester && !m.isInternal">
                      <div class="msg-head">
                        <strong>{{ m.authorName || (m.isFromRequester ? 'Usuario' : 'Soporte') }}</strong>
                        @if (m.isInternal) { <app-badge tone="warning" text="Nota interna" /> }
                        <span [title]="m.createdAt | apiDate">{{ m.createdAt | relative }}</span>
                      </div>
                      <div class="msg-body">{{ m.body }}</div>
                      @if (m.attachmentIds?.length) {
                        <app-ticket-attachments [ticketId]="t.ticketId" [attachments]="attachmentsOf(m.attachmentIds)" />
                      }
                    </div>
                  }
                }
              </div>
            </div>

            @if (t.status !== 'Cerrado') {
              <div class="composer" [class.internal]="internal()">
                <div class="segmented" role="tablist">
                  <button type="button" [class.active]="!internal()" (click)="internal.set(false)">Responder al usuario</button>
                  <button type="button" [class.active]="internal()" (click)="internal.set(true)">Nota interna</button>
                </div>
                <textarea rows="4" [ngModel]="text()" (ngModelChange)="text.set($event)"
                  [placeholder]="internal() ? 'Solo visible para el equipo…' : 'El usuario recibirá esta respuesta por correo…'"></textarea>
                @if (images().length) {
                  <div class="attachments">
                    @for (img of images(); track $index) {
                      <div class="attachment-pending">
                        <div class="attachment-thumb" [title]="img.fileName"><img [src]="img.dataUrl" [alt]="img.fileName" /></div>
                        <button type="button" class="attachment-remove" aria-label="Quitar imagen" (click)="removeImage($index)">
                          <app-icon name="x" [size]="12" />
                        </button>
                      </div>
                    }
                  </div>
                }
                <div class="row row-wrap">
                  <input #fileInput type="file" accept="image/png,image/jpeg,image/webp" multiple hidden
                    (change)="addImages(fileInput.files); fileInput.value = ''" />
                  <button type="button" class="btn btn-ghost btn-sm" [disabled]="busy() || images().length >= maxImages"
                    (click)="fileInput.click()" title="PNG, JPG o WebP · máx. 3 MB">
                    <app-icon name="paperclip" [size]="15" /> Adjuntar imagen ({{ images().length }}/{{ maxImages }})
                  </button>
                  @if (!internal()) {
                    <label class="row small muted">
                      Y dejar en
                      <select style="width: auto" [ngModel]="replyStatus()" (ngModelChange)="replyStatus.set($event)">
                        <option value="">(sin cambio)</option>
                        <option value="EsperandoUsuario">Esperando usuario</option>
                        <option value="EnProgreso">En progreso</option>
                        <option value="Resuelto">Resuelto</option>
                      </select>
                    </label>
                  }
                  <span class="grow"></span>
                  <button class="btn btn-primary" [disabled]="busy() || (text().trim().length < 2 && !images().length)" (click)="send()">
                    @if (busy()) { <span class="spinner"></span> } @else { <app-icon name="send" [size]="16" /> }
                    {{ internal() ? 'Guardar nota' : 'Enviar respuesta' }}
                  </button>
                </div>
              </div>
            }
          </div>

          <aside class="card">
            <div class="side-section">
              <h3>SLA</h3>
              @if (closedLike()) {
                <span class="muted">{{ t.status | label }} {{ (t.resolvedAt || t.closedAt) | relative }}</span>
              } @else {
                <span class="due" [class.due-overdue]="t.isOverdue" [class.due-ok]="!t.isOverdue">
                  <app-icon [name]="t.isOverdue ? 'alert' : 'clock'" [size]="14" />
                  {{ t.isOverdue ? 'Vencido' : 'Vence' }} {{ t.dueAt | relative }}
                </span>
                <small class="muted">{{ t.dueAt | apiDate }}</small>
              }
              <small class="muted">Primera respuesta: {{ t.firstResponseAt ? (t.firstResponseAt | apiDate) : 'pendiente' }}</small>
            </div>
            <div class="side-section">
              <h3>Responsable</h3>
              <app-assign-control [assignedToId]="t.assignedToId" [assignedToName]="t.assignedToName"
                [disabled]="busy() || t.status === 'Cerrado'" (assign)="assign($event)" />
            </div>
            <div class="side-section">
              <h3>Prioridad</h3>
              <select [ngModel]="t.priority" (ngModelChange)="changePriority($event)" [disabled]="busy() || t.status === 'Cerrado'" aria-label="Prioridad">
                @for (p of priorities; track p) { <option [value]="p">{{ p | label }}</option> }
              </select>
              <small class="hint">Cambiarla recalcula el SLA desde la creación.</small>
            </div>
            <div class="side-section">
              <h3>Estado</h3>
              @if (t.status === 'Cerrado') {
                <span class="muted">Ticket cerrado: el usuario debe crear uno nuevo.</span>
              } @else {
                <div class="row row-wrap">
                  @for (s of nextStatuses(); track s) {
                    <button class="btn btn-sm" [class.btn-ghost]="s !== 'Cerrado'" [class.btn-danger-ghost]="s === 'Cerrado'"
                      [disabled]="busy()" (click)="changeStatus(s)">{{ s | label }}</button>
                  }
                </div>
              }
            </div>
            <div class="side-section">
              <h3>Usuario</h3>
              <dl class="kv">
                <dt>Nombre</dt><dd>{{ t.requesterName || '—' }}</dd>
                <dt>Correo</dt><dd>@if (t.requesterEmail) { <a [href]="'mailto:' + t.requesterEmail">{{ t.requesterEmail }}</a> } @else { — }</dd>
                <dt>Categoría</dt><dd>{{ t.category | label }}</dd>
              </dl>
            </div>
            <div class="side-section">
              <h3>Fechas</h3>
              <dl class="kv">
                <dt>Creado</dt><dd>{{ t.createdAt | apiDate }}</dd>
                <dt>Actualizado</dt><dd>{{ t.updatedAt | apiDate }}</dd>
                <dt>Resuelto</dt><dd>{{ t.resolvedAt | apiDate }}</dd>
                <dt>Cerrado</dt><dd>{{ t.closedAt | apiDate }}</dd>
              </dl>
            </div>
          </aside>
        </div>
      } @else if (!error()) {
        <div class="loading-row"><span class="spinner"></span> Cargando ticket…</div>
      }
    </div>
  `,
})
export class TicketDetailPage {
  private readonly api = inject(TicketsApi);
  private readonly notify = inject(NotifyService);

  readonly id = input.required<string>();

  protected readonly priorities = TICKET_PRIORITIES;
  protected readonly ticket = signal<TicketDetail | null>(null);
  protected readonly error = signal<string | null>(null);
  protected readonly busy = signal(false);
  protected readonly internal = signal(false);
  protected readonly text = signal('');
  protected readonly replyStatus = signal<TicketStatus | ''>('EsperandoUsuario');
  protected readonly images = signal<PendingImage[]>([]);
  protected readonly maxImages = MAX_IMAGES;

  protected readonly initialAttachments = computed(() =>
    (this.ticket()?.attachments ?? []).filter((a) => !a.ticketMessageId),
  );

  protected readonly closedLike = computed(() => ['Resuelto', 'Cerrado'].includes(this.ticket()?.status ?? ''));
  protected readonly nextStatuses = computed(() => TICKET_STATUSES.filter((s) => s !== this.ticket()?.status));

  ngOnInit(): void {
    this.api.get(this.id()).subscribe({
      next: (t) => this.ticket.set(t),
      error: (err) => this.error.set(errorMessage(err)),
    });
  }

  send(): void {
    const internal = this.internal();
    const status = internal ? null : this.replyStatus() || null;
    const images = this.images().map(({ fileName, dataUrl }) => ({ fileName, dataUrl }));
    let message = this.text().trim();
    if (message.length < 2 && images.length) message = 'Adjunto imágenes.';
    this.run(
      this.api.reply(this.id(), message, internal, status, images),
      internal ? 'Nota interna guardada.' : 'Respuesta enviada al usuario.',
      () => {
        this.text.set('');
        this.images.set([]);
      },
    );
  }

  protected attachmentsOf(ids: string[] | undefined): TicketAttachment[] {
    const all = this.ticket()?.attachments ?? [];
    return (ids ?? []).map((id) => all.find((a) => a.attachmentId === id)).filter((a): a is TicketAttachment => !!a);
  }

  protected async addImages(files: FileList | null): Promise<void> {
    if (!files?.length) return;
    const room = MAX_IMAGES - this.images().length;
    const list = Array.from(files);
    if (list.length > room) this.notify.error(`Puedes adjuntar hasta ${MAX_IMAGES} imágenes por respuesta.`);
    const accepted: PendingImage[] = [];
    for (const file of list.slice(0, Math.max(0, room))) {
      if (!IMAGE_TYPES.includes(file.type)) {
        this.notify.error(`${file.name}: solo se permiten imágenes PNG, JPG o WebP.`);
        continue;
      }
      if (file.size > MAX_IMAGE_BYTES) {
        this.notify.error(`${file.name}: supera el máximo de 3 MB.`);
        continue;
      }
      accepted.push({ fileName: file.name, dataUrl: await readAsDataUrl(file), size: file.size });
    }
    if (accepted.length) this.images.update((current) => [...current, ...accepted]);
  }

  protected removeImage(index: number): void {
    this.images.update((current) => current.filter((_, i) => i !== index));
  }

  assign(userId: string | null): void {
    this.run(this.api.assign(this.id(), userId), userId ? 'Ticket asignado.' : 'Asignación retirada.');
  }

  changePriority(priority: TicketPriority): void {
    if (priority === this.ticket()?.priority) return;
    this.run(this.api.changePriority(this.id(), priority), `Prioridad cambiada a ${label(priority)}.`);
  }

  async changeStatus(status: TicketStatus): Promise<void> {
    const { ok, text } = await this.notify.confirm({
      title: `Cambiar a “${label(status)}”`,
      message:
        status === 'Cerrado'
          ? 'Un ticket cerrado no se puede reabrir. Se notificará al usuario por correo.'
          : 'Se notificará al usuario por correo.',
      confirmText: 'Cambiar estado',
      danger: status === 'Cerrado',
      input: { label: 'Mensaje visible para el usuario (opcional)', multiline: true },
    });
    if (!ok) return;
    this.run(this.api.changeStatus(this.id(), status, text), 'Estado actualizado.');
  }

  private run(call: Observable<TicketDetail>, success: string, after?: () => void): void {
    this.busy.set(true);
    call.subscribe({
      next: (t) => {
        this.ticket.set(t);
        this.busy.set(false);
        this.notify.success(success);
        after?.();
      },
      error: (err) => {
        this.busy.set(false);
        this.notify.error(errorMessage(err));
        // Si falló un cambio desde un <select>, recargar para que el control vuelva al valor real.
        this.api.get(this.id()).subscribe({ next: (t) => this.ticket.set(t), error: () => undefined });
      },
    });
  }
}

function readAsDataUrl(file: File): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result));
    reader.onerror = () => reject(reader.error);
    reader.readAsDataURL(file);
  });
}
