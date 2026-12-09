import { Component, computed, inject, signal } from '@angular/core';
import { NavigationEnd, Router, RouterLink, RouterLinkActive, RouterOutlet } from '@angular/router';
import { filter } from 'rxjs';
import { takeUntilDestroyed } from '@angular/core/rxjs-interop';
import { AuthService } from '../../core/auth/auth.service';
import { NotifyService } from '../../core/ui/notify.service';
import { label } from '../../core/labels';
import { ImageSrcPipe, InitialsPipe } from '../../shared/pipes';
import { IconComponent } from '../../shared/ui';

interface NavItem {
  path: string;
  label: string;
  icon: string;
  adminOnly?: boolean;
}

const NAV: NavItem[] = [
  { path: '/dashboard', label: 'Resumen', icon: 'dashboard' },
  { path: '/indicadores', label: 'Indicadores', icon: 'chart' },
  { path: '/pqrs', label: 'PQRS', icon: 'inbox' },
  { path: '/tickets', label: 'Tickets', icon: 'ticket' },
  { path: '/usuarios', label: 'Usuarios', icon: 'users', adminOnly: true },
  { path: '/finanzas', label: 'Finanzas', icon: 'wallet', adminOnly: true },
  { path: '/planes', label: 'Planes', icon: 'card', adminOnly: true },
  { path: '/catalogo-tecnico', label: 'Catálogo técnico', icon: 'layers', adminOnly: true },
  { path: '/division-politica', label: 'División política', icon: 'globe', adminOnly: true },
  { path: '/planificacion', label: 'Micro y mesociclos', icon: 'calendar', adminOnly: true },
];

@Component({
  selector: 'app-shell',
  imports: [RouterOutlet, RouterLink, RouterLinkActive, IconComponent, InitialsPipe, ImageSrcPipe],
  styleUrl: './shell.component.scss',
  template: `
    <aside class="sidebar" [class.open]="menuOpen()">
      <a routerLink="/dashboard" class="logo"><img src="img/isologo-h-crema.svg" alt="Boccia Coaching" /></a>
      <span class="logo-tag">Back office</span>
      <nav>
        @for (item of nav(); track item.path) {
          <a [routerLink]="item.path" routerLinkActive="active"><app-icon [name]="item.icon" [size]="20" /> {{ item.label }}</a>
        }
      </nav>
      <div class="me">
        <span class="avatar">{{ auth.displayName() | initials }}@if (auth.profile()?.image | imageSrc; as src) { <img [src]="src" alt="" (error)="$any($event.target).style.display = 'none'" /> }</span>
        <div class="me-text">
          <strong>{{ auth.displayName() }}</strong>
          <small>{{ roleText() }}</small>
        </div>
        <button class="icon-btn" title="Cerrar sesión" aria-label="Cerrar sesión" (click)="logout()"><app-icon name="logout" /></button>
      </div>
    </aside>
    @if (menuOpen()) { <div class="scrim" (click)="menuOpen.set(false)"></div> }

    <div class="main">
      <header class="topbar">
        <button class="icon-btn" aria-label="Abrir menú" (click)="menuOpen.set(true)"><app-icon name="menu" /></button>
        <img src="img/isologo-horizontal.png" alt="Boccia Coaching" />
      </header>
      <router-outlet />
    </div>
  `,
})
export class ShellComponent {
  protected readonly auth = inject(AuthService);
  private readonly notify = inject(NotifyService);
  protected readonly menuOpen = signal(false);
  protected readonly nav = computed(() => NAV.filter((n) => !n.adminOnly || this.auth.isAdmin()));
  protected readonly roleText = computed(() =>
    this.auth
      .roles()
      .filter((r) => r === 'Admin' || r === 'Support')
      .map((r) => label(r))
      .join(' · '),
  );

  constructor() {
    inject(Router)
      .events.pipe(
        filter((e) => e instanceof NavigationEnd),
        takeUntilDestroyed(),
      )
      .subscribe(() => this.menuOpen.set(false));
  }

  async logout(): Promise<void> {
    const { ok } = await this.notify.confirm({
      title: 'Cerrar sesión',
      message: '¿Quieres salir del back office?',
      confirmText: 'Salir',
    });
    if (ok) this.auth.logout();
  }
}
