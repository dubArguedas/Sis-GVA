# Instrucciones del proyecto

- Limita el trabajo al sprint solicitado. Sprint 01 cubre arquitectura, datos y verificación técnica.
- Usa la conexión existente de Supabase. Antes de mutar una base remota, confirma que corresponde a desarrollo e inspecciona su estado.
- Conserva las migraciones aplicadas. Versiona los cambios posteriores como nuevas migraciones.
- Mantén RLS, permisos explícitos y pruebas por rol para cambios de autorización.
- Mantén las credenciales fuera de Git, los logs y cualquier variable pública de Next.js.
- Aplica Superpowers a la planificación de arquitectura. Consulta Context7 si hay incertidumbre técnica. Sprint 01 prescinde de Skills de diseño y Playwright.
- Usa `npm test` para probar las reglas en PostgreSQL embebido y `npm run build` para verificar la compilación de Next.js.

<!-- BEGIN:nextjs-agent-rules -->

## This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` (resolved from this file's directory; in monorepos the `next` package may not be visible from the repo root) before writing any code. Heed deprecation notices.

This block is written and re-added by `next dev` — verify at `node_modules/next/dist/server/lib/generate-agent-files.js`. Removing it from a diff only re-creates the uncommitted change; committing it with your work keeps the tree clean.

<!-- END:nextjs-agent-rules -->
