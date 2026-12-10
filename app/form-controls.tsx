'use client';

import { useRef, type ReactNode } from 'react';
import { useFormStatus } from 'react-dom';
import { Button } from './ui';

export function Submit({ children, pendingLabel = 'Guardando…' }: { children: ReactNode; pendingLabel?: string }) {
  const { pending } = useFormStatus();
  return <Button disabled={pending}>{pending ? pendingLabel : children}</Button>;
}

export function Modal({ trigger, title, children }: { trigger: string; title: string; children: ReactNode }) {
  const dialog = useRef<HTMLDialogElement>(null);
  return <>
    <Button type="button" className="secondary" onClick={() => dialog.current?.showModal()}>{trigger}</Button>
    <dialog className="dialog" aria-label={title} ref={dialog}>
      <div className="section-heading"><h2>{title}</h2><Button type="button" className="secondary" onClick={() => dialog.current?.close()}>Cerrar</Button></div>
      {children}
    </dialog>
  </>;
}
