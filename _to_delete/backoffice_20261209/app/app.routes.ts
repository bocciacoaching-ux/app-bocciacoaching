import { Routes } from '@angular/router';
import { adminGuard, backOfficeGuard, guestGuard, signedInGuard } from './core/auth/guards';

export const routes: Routes = [
  {
    path: 'login',
    title: 'Ingresar · Boccia Back Office',
    canActivate: [guestGuard],
    loadComponent: () => import('./features/auth/login.page').then((m) => m.LoginPage),
  },
  {
    path: 'cambiar-contrasena',
    title: 'Cambiar contraseña · Boccia Back Office',
    canActivate: [signedInGuard],
    loadComponent: () => import('./features/auth/change-password.page').then((m) => m.ChangePasswordPage),
  },
  {
    path: '',
    canActivate: [backOfficeGuard],
    loadComponent: () => import('./features/shell/shell.component').then((m) => m.ShellComponent),
    children: [
      { path: '', pathMatch: 'full', redirectTo: 'dashboard' },
      {
        path: 'dashboard',
        title: 'Resumen · Boccia Back Office',
        loadComponent: () => import('./features/dashboard/dashboard.page').then((m) => m.DashboardPage),
      },
      {
        path: 'indicadores',
        title: 'Indicadores de la app · Boccia Back Office',
        loadComponent: () => import('./features/indicators/indicators.page').then((m) => m.IndicatorsPage),
      },
      {
        path: 'pqrs',
        title: 'PQRS · Boccia Back Office',
        loadComponent: () => import('./features/pqrs/pqrs-list.page').then((m) => m.PqrsListPage),
      },
      {
        path: 'pqrs/:id',
        title: 'Detalle PQRS · Boccia Back Office',
        loadComponent: () => import('./features/pqrs/pqrs-detail.page').then((m) => m.PqrsDetailPage),
      },
      {
        path: 'tickets',
        title: 'Tickets · Boccia Back Office',
        loadComponent: () => import('./features/tickets/tickets-list.page').then((m) => m.TicketsListPage),
      },
      {
        path: 'tickets/:id',
        title: 'Detalle ticket · Boccia Back Office',
        loadComponent: () => import('./features/tickets/ticket-detail.page').then((m) => m.TicketDetailPage),
      },
      {
        path: 'usuarios',
        title: 'Usuarios · Boccia Back Office',
        canActivate: [adminGuard],
        loadComponent: () => import('./features/users/users-list.page').then((m) => m.UsersListPage),
      },
      {
        path: 'usuarios/:id',
        title: 'Usuario · Boccia Back Office',
        canActivate: [adminGuard],
        loadComponent: () => import('./features/users/user-detail.page').then((m) => m.UserDetailPage),
      },
      {
        path: 'finanzas',
        title: 'Finanzas · Boccia Back Office',
        canActivate: [adminGuard],
        loadComponent: () => import('./features/finance/finance.page').then((m) => m.FinancePage),
      },
      {
        path: 'planificacion',
        title: 'Planificación · Boccia Back Office',
        canActivate: [adminGuard],
        loadComponent: () =>
          import('./features/planning/planning-names.page').then((m) => m.PlanningNamesPage),
      },
      {
        path: 'catalogo-tecnico',
        title: 'Catálogo técnico · Boccia Back Office',
        canActivate: [adminGuard],
        loadComponent: () =>
          import('./features/technical/technical-catalog.page').then((m) => m.TechnicalCatalogPage),
      },
      {
        path: 'division-politica',
        title: 'División política · Boccia Back Office',
        canActivate: [adminGuard],
        loadComponent: () => import('./features/geo/geo-catalog.page').then((m) => m.GeoCatalogPage),
      },
      {
        path: 'planes',
        title: 'Planes · Boccia Back Office',
        canActivate: [adminGuard],
        loadComponent: () => import('./features/plans/plans.page').then((m) => m.PlansPage),
      },
    ],
  },
  { path: '**', redirectTo: '' },
];
