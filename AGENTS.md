# Instrucciones del proyecto

- Limita el trabajo al sprint solicitado. Sprint 01 cubre arquitectura, datos y verificación técnica.
- Usa la conexión existente de Supabase. Antes de mutar una base remota, confirma que corresponde a desarrollo e inspecciona su estado.
- Conserva las migraciones aplicadas. Versiona los cambios posteriores como nuevas migraciones.
- Mantén RLS, permisos explícitos y pruebas por rol para cambios de autorización.
- Mantén las credenciales fuera de Git, los logs y cualquier variable pública de Next.js.
- Aplica Superpowers a la planificación de arquitectura. Consulta Context7 si hay incertidumbre técnica. Sprint 01 prescinde de Skills de diseño y Playwright.
- Usa `npm test` para probar las reglas en PostgreSQL embebido y `npm run build` para verificar la compilación de Next.js.
