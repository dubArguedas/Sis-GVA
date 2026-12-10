'use client';

import { Button, Notice } from '../ui';

export default function ErrorScreen({ reset }: { reset: () => void }) {
  return <><Notice error>No pudimos consultar el panel. Revisa tu conexión.</Notice><Button onClick={reset}>Reintentar</Button></>;
}
