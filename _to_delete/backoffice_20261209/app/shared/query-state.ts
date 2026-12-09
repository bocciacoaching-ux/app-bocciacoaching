import { Signal, computed, inject } from '@angular/core';
import { toSignal } from '@angular/core/rxjs-interop';
import { ActivatedRoute, Params, Router } from '@angular/router';

/**
 * Filtros de las bandejas guardados en la URL (?status=...&page=2), para que los enlaces
 * del dashboard abran la bandeja filtrada y "Atrás" conserve la vista.
 */
export function queryState(): {
  params: Signal<Params>;
  get: (key: string) => string;
  flag: (key: string) => boolean;
  page: Signal<number>;
  set: (changes: Params, resetPage?: boolean) => void;
  clear: () => void;
} {
  const route = inject(ActivatedRoute);
  const router = inject(Router);
  const params = toSignal(route.queryParams, { initialValue: route.snapshot.queryParams });

  const get = (key: string) => String(params()[key] ?? '');
  const flag = (key: string) => params()[key] === 'true';
  const page = computed(() => Math.max(1, Number(params()['page']) || 1));

  const set = (changes: Params, resetPage = true) => {
    const next: Params = { ...params(), ...changes };
    if (resetPage && !('page' in changes)) delete next['page'];
    for (const k of Object.keys(next)) if (next[k] === '' || next[k] === null || next[k] === false) delete next[k];
    void router.navigate([], { relativeTo: route, queryParams: next, replaceUrl: true });
  };
  const clear = () => void router.navigate([], { relativeTo: route, queryParams: {}, replaceUrl: true });

  return { params, get, flag, page, set, clear };
}
