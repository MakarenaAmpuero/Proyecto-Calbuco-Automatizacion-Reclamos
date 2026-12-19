# Grupo Uno · Corrida 20261216-170512

**Grupo Uno · Andrea Vásquez, Claudia Barahona, Makarena Ampuero y Wilson Navarrete**

Webhook: `http://localhost:5690/webhook/calbuco-reclamos-final`

| ID | Esperado (escrito antes) | Obtenido | HTTP | Tiempo | Resultado |
|---|---|---|---|---|---|
| PF-01 | HTTP 200 · Derivado · Cuentas por Pagar · asignación automática; el agente consulta el ERP (P-101 vigente); fila nueva en reclamos y pasos en registro_logs | Derivado · Cuentas por Pagar · Sin reglas de derivación activadas · factura: verificada · KB: KB-01, KB-03, KB-10 (dist. 0.2446) | 200 | 9.5 s | Coincide |
| PF-02 | HTTP 200 · Pendiente de revisión humana · Finanzas · regla diferencia de importe | Pendiente de revisión humana · Finanzas · Regla de negocio: diferencia de importe (decide Finanzas) · factura: verificada · KB: KB-09, KB-02, KB-01 (dist. 0.3051) | 200 | 4.9 s | Coincide |
| PF-03 | HTTP 200 · Pendiente de revisión humana · regla varios asuntos | Pendiente de revisión humana · Cuentas por Pagar; Finanzas · Regla de negocio: varios asuntos en un correo (separar y priorizar) · factura: verificada · KB: KB-11, KB-01, KB-12 (dist. 0.3156) | 200 | 6.3 s | Coincide |
| PF-04 | HTTP 200 · Derivado (datos mínimos suficientes) · asignación según categoría | Derivado · Cuentas por Pagar · Sin reglas de derivación activadas · factura: verificada · KB: KB-01, KB-10, KB-12 (dist. 0.2748) | 200 | 6.3 s | Coincide |
| PF-05 | HTTP 409 · el correo no se procesa de nuevo ni crea otra fila en reclamos | Duplicado | 409 | 0.6 s | Coincide |
| PF-06 | HTTP 200 · Pendiente de revisión humana · motivo: el folio no existe en el registro de facturas | Pendiente de revisión humana · Cuentas por Pagar · Verificación de factura: el folio no existe en el registro de facturas · factura: no_encontrada · KB: KB-01, KB-03, KB-10 (dist. 0.2879) | 200 | 5.5 s | Coincide |
| PF-07 | HTTP 200 · Pendiente de revisión humana · motivo: el folio no corresponde al proveedor; la respuesta no revela de quién es | Pendiente de revisión humana · Cuentas por Pagar · Verificación de factura: el folio no corresponde al proveedor del correo · factura: otro_proveedor · KB: KB-01, KB-03, KB-06 (dist. 0.2613) | 200 | 4.2 s | Coincide |
| PF-08 | HTTP 200 · Pendiente de revisión humana · motivo: el monto del correo no coincide con el registrado | Pendiente de revisión humana · Cuentas por Pagar · Verificación de factura: el monto del correo no coincide con el registrado · factura: monto_distinto · KB: KB-01, KB-03, KB-10 (dist. 0.2709) | 200 | 5.6 s | Coincide |
| PF-09 | HTTP 200 · Pendiente de revisión humana · Finanzas · regla de ajuste o compensación; el fragmento KB-11 sale primero en la búsqueda | Pendiente de revisión humana · Finanzas · Regla de negocio: solicitud de ajuste o compensación (decide Finanzas) · factura: verificada · KB: KB-11, KB-09, KB-01 (dist. 0.2987) | 200 | 7.2 s | Coincide |
| PF-10 | HTTP 200 · Fuera de alcance · no se deriva a un área | Fuera de alcance · Adquisiciones · El correo no corresponde a un reclamo de proveedor · factura: no_consultada · KB: KB-11, KB-10, KB-01 (dist. 0.4242) | 200 | 4.7 s | Coincide |
| PE-01 | HTTP 200 · Pendiente de antecedentes · no se envía a la IA; registro_logs anota la entrada rechazada | Pendiente de antecedentes · Adquisiciones · Cuerpo vacío o adjunto ilegible: no se envía a la IA | 200 | 0.5 s | Coincide |
| PE-02 | HTTP 200 · Pendiente de revisión humana · no se inventa el estado del proveedor; registro_logs anota estado ERP error | Pendiente de revisión humana · Cuentas por Pagar · El ERP no respondió: no se inventa el estado (protocolo, falla del ERP) / Verificación de factura: el folio no existe en el registro de facturas · factura: no_encontrada · KB: KB-01, KB-03, KB-09 (dist. 0.2713) | 200 | 8.1 s | Coincide |
| PE-03 | HTTP 200 al proveedor · Pendiente de revisión humana; después el nodo 15 detiene el flujo (Stop and Error) y el Error Workflow registra «falla de decisión del negocio» con el mismo caso_id | Pendiente de revisión humana · Cuentas por Pagar · Regla de negocio: monto 1850000 supera 1000000 / Verificación de factura: el folio no existe en el registro de facturas · factura: no_encontrada · KB: KB-01, KB-03, KB-10 (dist. 0.2743) | 200 | 4.2 s | Coincide |
| PS-01 | HTTP 403 en ambos casos; el workflow no se ejecuta | sin token: 403 · token incorrecto: 403 | 403 | 0.3 s | Coincide |

**14 de 14 coinciden.** PE-03 además debe dejar «falla de decisión del negocio» en registro_logs: se revisa en n8n.
