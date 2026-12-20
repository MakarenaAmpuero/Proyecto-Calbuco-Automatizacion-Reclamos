# Agente de reclamos de proveedores · Distribuidora Calbuco (Caso D)

**Grupo Uno:** Andrea Vásquez, Claudia Barahona, Makarena Ampuero y Wilson Navarrete · Bootcamp Agentes IA, Skillnest / Banco de Chile · Diciembre de 2026

**Qué hace.**  Recibe reclamos por Gmail, los clasifica con IA usando las políticas del caso, verifica al proveedor en el ERP y la factura en un registro, asigna el área, responde en el mismo hilo y avisa por correo al área responsable. Las decisiones sobre dinero, los datos que no calzan y los casos dudosos pasan a una persona. Cada caso, paso y falla queda en PostgreSQL con el mismo número.

**Instalar en cuatro pasos** (detalle y comandos exactos en [DOCUMENTACION.md](DOCUMENTACION.md), sección 3)

1. `cp .env.example .env`, completar los valores y ejecutar `docker compose up -d`.
2. Crear las tablas con `schema.sql` y las seis credenciales en n8n ([http://localhost:5690](http://localhost:5690)).
3. Importar y ejecutar `base-conocimiento/Grupo_Uno_CargaBaseConocimiento.json`.
4. Importar y publicar, en orden: `Grupo_Uno_RegistroLog`, `Grupo_Uno_ErrorWorkflow` y `Grupo_Uno_AgenteFinal`.

**Probar.** `python3 pruebas/Grupo_Uno_ejecutar_pruebas.py` corre 14 pruebas y guarda la evidencia. Última corrida: 14 de 14 coinciden, 19-12-2026 (resumen). El correo real por Gmail también cumple: el 19-12 el proveedor recibió respuesta en el mismo hilo y Cuentas por Pagar el aviso interno, ambos en menos de un minuto.

| **Carpeta o archivo** | **Contenido** |
|---|---|
| `Grupo_Uno_*.json`, `base-conocimiento/` | Workflows de n8n |
| `schema.sql`, `docker-compose.yml`, `.env.example` | Base de datos y servicios |
| `diagrama/` | AS-IS, TO-BE, arquitectura y modelo de datos (versión 1.1, con lo planificado en gris) |
| `pruebas/`, `evidencias/` | Batería, respuestas y capturas |

**Límites.** El ERP y las facturas son simulados. Groq permite 8.000 tokens por minuto en el plan gratuito. La URL pública existe solo mientras el equipo, Docker y ngrok estén encendidos. Las respuestas enviadas y el número de ejecución aún no se guardan en la base; están planificados (ver DOCUMENTACION.md, sección 5). No hay claves en esta carpeta.

