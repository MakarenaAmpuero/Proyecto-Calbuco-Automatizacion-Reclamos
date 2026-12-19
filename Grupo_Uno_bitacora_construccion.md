# Bitácora de construcción · Proyecto final · Grupo Uno

Formato de las unidades 1 y 2: qué pasó, cómo se diagnosticó y qué se decidió.

## 13-12-2026 · Persistencia, logs y ruta de error

### 1. Las pruebas llegaban al workflow equivocado
- **Qué pasó:** se enviaron F1, F1 y X1 al webhook, pero `reclamos` y `registro_logs` quedaron vacías.
- **Diagnóstico:** en *Executions* las tres ejecuciones eran de `Claudia_Barahona_AgenteAvance2`. Ese workflow seguía publicado con la misma ruta (`/webhook/calbuco-reclamos`) y la versión final todavía no estaba importada.
- **Decisión:** se despublicó el agente del Avance 2 y se publicó `Grupo_Uno_AgenteFinal`. Dos workflows activos no pueden compartir la ruta de un webhook.

### 2. Límite de tokens de Groq (falla transitoria real)
- **Qué pasó:** el segundo y el tercer correo terminaron en error.
- **Diagnóstico:** el nodo *Groq Chat Model* respondió `429 · Rate limit reached for model openai/gpt-oss-120b … tokens per minute (TPM): Limit 8000`. Cada correo usa entre 2.200 y 2.900 tokens, así que tres correos seguidos superan el límite del plan gratuito. El propio mensaje pide esperar entre 2 y 9 segundos.
- **Decisión:** es una **falla transitoria**. El nodo `6. AI Agent reclamos` reintenta 3 veces con 5 segundos de espera (máximo que permite n8n por intento), y las pruebas se envían con 20 a 25 segundos de separación. Si se agotan los reintentos, el Error Workflow la registra como «falla transitoria». Mejora para el roadmap: plan de pago de Groq o un modelo con más cuota.

### 3. El Error Workflow no se ejecutaba
- **Qué pasó:** el *Stop and Error* de X1 detuvo el flujo con el mensaje correcto, pero no apareció ninguna fila de falla en `registro_logs`.
- **Diagnóstico:** la configuración estaba bien (`errorWorkflow` asignado), pero `Grupo_Uno_ErrorWorkflow` no estaba publicado. El de la práctica 6.9, que sí funcionaba, estaba publicado. En n8n 2.x el Error Workflow corre en su versión publicada.
- **Decisión:** se publicó el Error Workflow. Prueba con `MSG-X1-B`: fila `falla de decisión del negocio` con el mismo `caso_id` del caso.

### 4. Mensaje de la regla de negocio contradictorio
- **Qué pasó:** X1 (consulta de estado por $1.850.000) se derivó a Cuentas por Pagar, pero el *Stop and Error* decía «requiere aprobación de Finanzas».
- **Decisión:** el mensaje quedó neutral («requiere la revisión de una persona del área responsable»). El área la decide la categoría; el monto solo obliga a la revisión humana.

## Resultado comprobado (ejecuciones 294, 301, 303, 310)
| Caso | Respuesta | `reclamos` | `registro_logs` |
|---|---|---|---|
| F1 | 200 · Derivado a Cuentas por Pagar | fila creada | 6 pasos en orden |
| F1 repetido | 409 · Duplicado | sin fila nueva | validación de duplicado |
| X1-B ($1.850.000) | 200 · Pendiente de revisión humana | fila creada | pasos + falla de decisión del negocio |

Las filas de estas pruebas se borran antes de ejecutar el registro oficial de pruebas.

## 13-12-2026 (noche) · Sincronización del JSON con n8n

### 5. El JSON local no tenía la entrada por Gmail
- **Qué pasó:** el archivo `Grupo_Uno_AgenteFinal.json` tenía 41 nodos y ninguno de Gmail, aunque en n8n el agente ya recibía y respondía correos.
- **Diagnóstico:** los nodos de Gmail se agregaron en el editor de n8n después de exportar. El workflow publicado (`q3HOshrrOfqgnjEx`) tenía 47 nodos.
- **Decisión:** se exportó de nuevo desde n8n. Entran 6 nodos: `Gmail Trigger (reclamos)`, `G0. Gmail → formato del webhook`, `1F. IF Entró por webhook`, `13A. IF Entró por Gmail`, `13C. IF Hay respuesta para el proveedor` y `13G. Responder por Gmail (mismo hilo)`. También cambian los parámetros de 7 nodos existentes (webhook, parámetros, duplicado, datos mínimos, monto y la nota). Las credenciales quedan solo por nombre (`Gmail Calbuco (prueba)`), sin ID ni claves; se revisó que el archivo no contenga claves. El `errorWorkflow` sigue asignado. La versión anterior quedó en `Avance 3/respaldos/`, fuera de la carpeta de entrega.

## 13-12-2026 (noche) · Seguridad y registro oficial de pruebas

### 6. El webhook aceptaba llamadas de cualquiera
- **Qué pasó:** el webhook `/webhook/calbuco-reclamos-final` no pedía autenticación, y `MODO_PRUEBAS` seguía en `true`.
- **Decisión:** el webhook exige la cabecera `X-Webhook-Token` (credencial *Token webhook Calbuco*, tipo Header Auth; el valor está solo en n8n y en el `.env`, que no se sube). `MODO_PRUEBAS` quedó en `false`. Prueba PS-01: sin token y con token incorrecto, respuesta 403 y ninguna ejecución.

### 7. Registro oficial de pruebas
- **Qué se hizo:** se escribieron los resultados esperados en `pruebas/Grupo_Uno_bateria_final.json` antes de ejecutar, y se corrieron 5 funcionales (PF-01 a PF-05, con PF-04 como caso límite y PF-05 como duplicado), 3 de error de las tres categorías (PE-01 de datos, PE-02 transitoria, PE-03 de decisión del negocio) y una de seguridad (PS-01), con 25 segundos entre pruebas.
- **Resultado:** 9 de 9 coinciden (ejecuciones 405 a 446 del agente y 453 del Error Workflow). Cada prueba usó un `message_id` y un `thread_id` nuevos (sufijo `-202612132222`), así no se mezclaron con las filas de pruebas anteriores. El registro está en Google Sheets.

## 14-12-2026 · Diseño alineado con lo construido

### 8. El TO-BE y la arquitectura no coincidían con el agente final
- **Qué pasó:** el TO-BE del Avance 2 nombraba los subworkflows SF-01 a SF-03 y su justificación decía que Gmail estaba «diseñado, aún no construido». El diagrama de arquitectura (Graphviz) mostraba el flujo en una sola columna y era difícil de leer.
- **Decisión:** el TO-BE final reemplaza SF-01 a SF-03 por lo que de verdad usa el agente (RegistroLog, Error Workflow, tabla `reclamos` con UPSERT y respuesta por Gmail en el mismo hilo), y la justificación trata Gmail como construido, con la prueba PG-01 pendiente. La arquitectura se rehízo en draw.io (`diagrama/arquitectura_logica.drawio`) con el flujo en zigzag y los servicios sobre el paso que los usa.
- **Matriz de priorización:** se revisaron los supuestos. Los cálculos cuadran (31,2 horas al mes, payback de 4,6 meses, ROI de 158,4 %); se corrigió la tabla de sensibilidad, que daba `#VALUE!` por números guardados como texto, el riesgo legal quedó en 4/5 en todas las hojas, se agregó Gemini como transferencia internacional de datos y se quitó Google Sheets, que el agente no usa.


## 16-12-2026 · Ajustes pedidos por el profesor en el Avance 2

### 9. El agente verificaba al proveedor, pero no la factura
- **Qué pasó:** un reclamo con un folio inexistente, de otro proveedor o con otro monto podía derivarse como si estuviera correcto.
- **Diagnóstico:** el ERP del curso solo tiene proveedores. No había ninguna fuente para comprobar facturas.
- **Decisión:** se creó la tabla `facturas` con los cuatro documentos del Caso D y se agregaron los nodos `7B. Buscar facturas` y `7C. Verificar facturas`, sin IA. Si el folio no existe, es de otro proveedor o el monto no coincide, el caso pasa a una persona. La respuesta al proveedor no revela de quién es la factura. El resultado queda en `reclamos.factura_estado` y en `registro_logs`.

### 10. Los fragmentos de la base de conocimiento eran muy amplios
- **Decisión:** KB-01 se separó por tema y se agregó un fragmento propio para ajustes y compensaciones (KB-11). La base pasó de 8 a 13 fragmentos. En PF-09, KB-11 sale primero.

### 11. n8n dejó de responder durante la primera corrida
- **Qué pasó:** las primeras llamadas devolvieron 503.
- **Diagnóstico:** Docker estaba sobrecargado.
- **Decisión:** se reinició Docker y se repitió la batería completa. El primer caso después del reinicio tardó más de un minuto; los siguientes, entre 4 y 10 segundos. Antes de la demo hay que enviar un caso de calentamiento.

### 12. Registro oficial de pruebas del 16-12-2026
- **Qué se hizo:** se agregaron PF-06 a PF-10 con su resultado esperado escrito antes de ejecutar, y se corrieron las 14 pruebas.
- **Resultado:** 14 de 14 coinciden. En PE-03, la ejecución 555 del agente terminó en error como se esperaba y la 562 del Error Workflow lo registró. La evidencia está en `pruebas/corrida_20261216-170512/`.
- **Pendiente:** PG-01, la prueba de ida y vuelta por Gmail.

## 16-12-2026 (noche) · Prueba real por Gmail

### 13. Los correos de prueba no entraban al agente
- **Qué pasó:** el filtro exigía la dirección con el alias «+calbuco» y los correos llegaban a la dirección normal.
- **Decisión:** la cuenta se creó solo para este trabajo, así que el agente lee todos los correos de Recibidos y descarta los que no son reclamos, como lo haría la analista. El filtro quedó en `in:inbox -from:me`. No toma Spam ni los correos que envía la propia cuenta.

### 14. Los casos nuevos pasaban también por la ruta de duplicado
- **Qué pasó:** al editar el workflow se activó «Always Output Data» en cinco nodos. En `1C. IF Duplicado`, esa opción agrega un elemento vacío a la primera salida, y cada caso nuevo dejaba además un registro falso de «duplicado».
- **Decisión:** se desactivó en los cinco nodos. La ejecución 627 comprobó que un caso nuevo ya no pasa por esa ruta.

### 15. PG-01: correo real, de ida y vuelta
- **Resultado:** ejecución 635. Un correo sobre F-911, enviado por Andrea desde otra cuenta, quedó «Pendiente de revisión humana», en Finanzas, y recibió respuesta en el mismo hilo. Antes, dos correos sin proveedor identificable (ejecuciones 606 y 617) recibieron una solicitud de antecedentes.
- **Pendiente:** repetir la batería completa el 20-12-2026, porque la corrida 20261216-170512 es anterior a estos ajustes de la entrada.

## 16-12-2026 (noche) · Aviso interno al área

### 16. El área responsable no se enteraba del caso
- **Qué pasó:** el agente respondía al proveedor y guardaba el caso, pero nadie de Finanzas, Cuentas por Pagar o Adquisiciones recibía un aviso; tenían que revisar la tabla `reclamos`.
- **Decisión:** se agregaron los nodos `16. Preparar aviso al área`, `16B. Avisar al área por Gmail` y `Log · aviso al área`. Si el caso entró por Gmail y quedó asignado o derivado a una persona, el área recibe un correo con el número de caso, el proveedor, la factura, el monto y el motivo. Las llamadas por webhook (pruebas) no generan aviso. Los buzones están en `0. Parámetros` (`CORREO_FINANZAS`, `CORREO_CUENTAS_POR_PAGAR`, `CORREO_ADQUISICIONES`); hoy apuntan a un buzón de prueba. Si Gmail falla, el aviso no se reintenta y `registro_logs` anota «no se pudo avisar».
- **Evidencia:** ejecución 643, lanzada desde el editor de n8n; aviso a Cuentas por Pagar del caso MSG-REC-01-643 (`evidencias/Grupo_Uno_GM-02_aviso_interno.png`).
- **Pendiente detectado el 19-12:** el JSON de la entrega (exportado a las 22:12 del 16-12) no tenía estos nodos. Se exportó de nuevo el 19-12 (53 nodos, sin claves).

## 19-12-2026 · Revisión antes de la entrega

### 17. El docker-compose se ajustó para instalar en otro equipo
- **Qué cambió:** se agregaron chequeos de salud (n8n parte cuando `postgres` y `pgvector` están listos), el visor `adminer` en `127.0.0.1:8080`, la versión de PostgreSQL fija (17.6) y `URL_PUBLICA` pasó a ser opcional (por defecto `http://localhost:5690`).
- **Decisión:** se actualizó la sección 3 de la documentación (cinco servicios, puertos y prueba sin ngrok) y `.env.example` dejó de usar ejemplos entre `< >`, porque `source .env` falla con esos signos.

### 18. La matriz de pruebas debía mostrar lo esperado frente a lo obtenido
- **Qué pasó:** el profesor pidió que cada prueba indique qué se esperaba y qué resultó. La primera matriz resumía PF-01 a PF-05 en una fila y describía mal PE-01 y PE-02.
- **Decisión:** `Grupo_Uno_Matriz_Casos_de_Prueba_v2.xlsx` y el registro en Google Sheets tienen una fila por prueba con el resultado ESPERADO (escrito antes de ejecutar) y el OBTENIDO (respuesta real del agente). PE-01 quedó como falla de datos (no llega a la IA) y PE-02 como falla transitoria (el ERP responde 500).

### 19. El motivo de la asignación automática se confundía con la revisión humana
- **Qué pasó:** los casos asignados al área decían «Sin reglas de derivación activadas», que puede leerse como que el caso no se derivó. Además, `requiere_revision_humana` se veía vacío en el visor.
- **Diagnóstico:** el campo nunca estuvo vacío: la columna es `NOT NULL` y una consulta mostró `false` en todos los casos sin revisión humana; el visor mostraba `false` como celda en blanco.
- **Decisión:** el nodo `11B` ahora dice «No se activaron reglas de revisión humana». El nodo `12. Armar respuesta` calcula `requiere_revision_humana` (true o false), que se devuelve en la respuesta, se guarda en `reclamos` y aparece en `registro_logs`. Se actualizaron las 14 filas antiguas con el texto nuevo. Las evidencias del 16-12 conservan el texto anterior, porque es lo que respondió el agente ese día.

### 20. Diagramas y documentos alineados con lo construido
- **Decisión:** la arquitectura muestra el nodo 16-16B y el aviso al área; el TO-BE incluye «avisar al área por correo» en las dos tareas de cierre del agente. Se agregó el requerimiento RF-09 en la documentación técnica y el diseño técnico, y se actualizaron README, presentación y backlog.
- **Pendiente:** repetir la batería completa el 20-12-2026 (incluido GM-02, el aviso al área) y confirmar la vigencia en la matriz. Se adelantó al 19-12 (ver 21).

### 21. Vigencia confirmada antes de la entrega
- **Batería:** se repitió el 19-12 a las 13:58 por la URL pública (`pruebas/corrida_20261219-135840/`): 14 de 14 coinciden. PF-01 y PF-04 ya muestran «No se activaron reglas de revisión humana». Los tiempos llegaron a 3 minutos por el túnel; ninguna prueba falló.
- **Prueba real por Gmail:** a las 14:47 Makarena escribió desde su correo «Consulta Factura F-910». El agente respondió en el mismo hilo a los 39 segundos (caso 1a28f6a6de8d49e3) y envió a los 36 segundos el aviso a Cuentas por Pagar: estado Derivado, P-101 vigente y F-910 verificada en el registro de facturas. Evidencia: `evidencias/Grupo_Uno_PG-01_respuesta_proveedor_19-12.png` y `evidencias/Grupo_Uno_GM-02_aviso_interno_19-12.png`.
- **Revisión cruzada de la instalación (componente 14):** Makarena y Andrea siguieron la sección 3 de la documentación y levantaron n8n; los pasos se entienden. Con esto quedan 15 de 16 componentes cerrados.
- **Pendiente:** ensayar la demo y grabar el video (componente 16), y GM-01, el correo sin código de proveedor, que no se repitió.
