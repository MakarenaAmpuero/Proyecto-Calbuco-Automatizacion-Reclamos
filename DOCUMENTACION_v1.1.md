# Documentación técnica · Grupo Uno · Agente de reclamos de proveedores (Calbuco, Caso D)

Andrea Vásquez, Claudia Barahona, Makarena Ampuero y Wilson Navarrete · Bootcamp Construcción de agentes IA y automatización de tareas (Skillnest / Banco de Chile) · Diciembre de 2026.

Documentación técnica en cinco secciones: descripción, diagrama, instalación, uso y limitaciones. El resumen de una página está en `README.md`; el ROI y los criterios de aceptación, en el diseño técnico.

## 1. Descripción

Adquisiciones de Distribuidora Calbuco recibe cerca de 180 reclamos de proveedores al mes por correo. Hoy una analista lee cada uno, busca antecedentes en planillas y lo reenvía: unos 12 minutos por reclamo y hasta un día hábil para asignar un responsable.

La solución es un agente en n8n que recibe el reclamo (por Gmail o por un webhook protegido con token), descarta duplicados y correos ilegibles, busca las políticas del caso en una base de conocimiento vectorial (pgvector), y le pide a un modelo de lenguaje (Groq, `openai/gpt-oss-120b`, temperatura 0) que clasifique el reclamo y verifique al proveedor en el ERP. Después, un paso fijo, sin IA, verifica cada factura contra un registro: que el folio exista, que sea de ese proveedor y que el monto coincida. Con eso decide: asigna el caso al área responsable o lo deriva a una persona cuando la decisión es sensible (diferencias de importe, ajustes, varios asuntos, montos sobre el umbral, baja confianza de la búsqueda, ERP con error o factura que no calza). Cada caso queda guardado en `reclamos`, cada paso en `registro_logs`, y el proveedor recibe respuesta por el mismo canal. Cuando el caso entra por Gmail y queda asignado o derivado a una persona, el agente además avisa por correo al área responsable (Finanzas, Cuentas por Pagar o Adquisiciones) con el número de caso, el proveedor, la factura, el monto y el motivo; las llamadas por webhook, que se usan para las pruebas, no generan aviso. Las fallas las clasifica un Error Workflow en tres categorías: transitoria, de datos y de decisión del negocio.

Sirve a Adquisiciones (recibe los casos clasificados), a Cuentas por Pagar y Finanzas (reciben los que les corresponden) y a los proveedores (reciben un número de caso y una respuesta inmediata).

### Requerimientos

| ID | Requerimiento | Criterio de aceptación | Cómo se verificó |
|---|---|---|---|
| RF-01 | Recibir reclamos por Gmail y por un webhook, y responder por el mismo canal | Un correo o un POST con token inicia el flujo y el proveedor recibe el número de caso | PF-01; Gmail: PG-01 (16-12) y correo real del 19-12 (caso 1a28f6a6de8d49e3) |
| RF-02 | No procesar dos veces el mismo correo | El mismo `message_id` responde 409 y no crea otra fila | PF-05 |
| RF-03 | No enviar a la IA correos vacíos o con adjunto ilegible | Queda «Pendiente de antecedentes» sin llamar al modelo | PE-01 |
| RF-04 | Clasificar el reclamo con las políticas del caso (RAG) | La respuesta trae categoría, área y los fragmentos usados con su distancia | PF-01 a PF-04, PF-09 |
| RF-05 | Verificar al proveedor en el ERP sin inventar datos | Si el ERP falla, el caso pasa a una persona y el estado no se inventa | PE-02 |
| RF-06 | Verificar que la factura exista, sea del proveedor y coincida en monto | `factura_estado` muestra el resultado; si no calza, el caso pasa a una persona | PF-06, PF-07, PF-08 |
| RF-07 | Derivar a una persona las decisiones sensibles | Diferencia de importe, ajustes, varios asuntos, monto sobre el umbral, baja confianza, ERP con error o factura que no calza van a revisión humana | PF-02, PF-03, PF-09, PE-02, PE-03 |
| RF-08 | Guardar cada caso y su trazabilidad | Fila en `reclamos` y pasos en `registro_logs` con el mismo `caso_id` | PF-01 |
| RF-09 | Avisar al área responsable | Si el caso entra por Gmail y queda asignado o derivado, el área recibe un correo interno con el número de caso y el motivo, y el envío queda en `registro_logs` (paso `aviso_area`) | Caso MSG-REC-01-643, aviso a Cuentas por Pagar (`evidencias/Grupo_Uno_GM-02_aviso_interno.png`) y correo real del 19-12, caso 1a28f6a6de8d49e3 (`evidencias/Grupo_Uno_GM-02_aviso_interno_19-12.png`) |
| RNF-01 | Seguridad | El webhook exige token en cabecera; ninguna clave en archivos ni en el repositorio | PS-01 |
| RNF-02 | Confiabilidad | Reintentos ante fallas transitorias (Gemini y Groq) y Error Workflow que clasifica la falla | PE-03 |
| RNF-03 | Disponibilidad para la demo | Accesible desde una URL pública fija por túnel HTTPS | Túnel ngrok con dominio de desarrollo |

## 2. Diagrama

![Arquitectura construida](diagrama/Grupo_Uno_Arquitectura_logica_final.png)

Arquitectura lógica: [`diagrama/Grupo_Uno_Arquitectura_logica_final.png`](diagrama/Grupo_Uno_Arquitectura_logica_final.png), [`.pdf`](diagrama/Grupo_Uno_Arquitectura_logica_final.pdf) y la fuente editable [`.drawio`](diagrama/Grupo_Uno_Arquitectura_logica_final.drawio). Refleja lo construido en el sprint, no el diseño planeado: dos disparadores (Gmail y webhook con token detrás del túnel), validaciones antes de la IA, RAG con pgvector, agente con herramienta al ERP, verificación de facturas, once condiciones de derivación, persistencia, respuesta por el mismo canal, aviso interno al área responsable (nodos 16 y 16B), la regla de monto que detiene el flujo y los dos workflows de apoyo (registro de pasos y Error Workflow).

Diagramas del proceso (BPMN, editables en draw.io):

- **AS-IS:** `diagrama/Grupo_Uno_AS-IS_final.png` y `.drawio`. Es el proceso manual actual.
- **TO-BE:** `diagrama/Grupo_Uno_TO-BE_final.png` y `.drawio`. Es el proceso con el agente; el cierre lo registra una persona.
- **Modelo de datos:** `diagrama/Grupo_Uno_Modelo_datos_v1.1.png` y `.drawio` (versión 1.1). En gris, lo planificado. Incluye la equivalencia con el modelo de referencia del curso: reclamos cumple el papel de consultas y registro_logs el de eventos_ejecucion.

| Servicio | Qué intercambia | Autenticación (credencial en n8n) |
|---|---|---|
| Gmail | Correos entrantes, respuestas en el mismo hilo y avisos internos al área responsable | OAuth 2.0 (`Gmail Calbuco (prueba)`) |
| Webhook del agente | Reclamo en JSON | Token en cabecera `X-Webhook-Token` (`Token webhook Calbuco`) |
| API de Gemini | Texto del correo → vector de 3072 dimensiones | API Key (`Gemini real (AI Studio)`) |
| Groq | Correo y contexto → clasificación en JSON | API Key (`Groq account`) |
| ERP del laboratorio (`api-lab`) | Código de proveedor → nombre y estado | `X-API-Key` (`Lab API Key (X-API-Key)`) |
| PostgreSQL + pgvector (`lab_rag`) | Base de conocimiento, casos, facturas simuladas y registro | Usuario y contraseña (`Postgres pgvector (lab_rag)`) |

## 3. Instalación

Requisitos: Docker Desktop, Python 3 para las pruebas, una cuenta gratuita de ngrok y claves propias de Groq y de Google AI Studio. Todos los comandos se ejecutan en la Terminal, dentro de la carpeta `Grupo_Uno_ProyectoFinal`.

**3.1. Completar el `.env`**
```bash
cd Grupo_Uno_ProyectoFinal
cp -n .env.example .env
```
Edita `.env` y reemplaza los cuatro primeros valores (sin espacios ni comillas). El archivo `.env` nunca se sube. `API_KEY_LAB` puede ser cualquier texto: es la clave que aceptará el ERP simulado. `URL_PUBLICA` es opcional: si no usas ngrok, déjala en `http://localhost:5690` (es el valor por defecto) y omite los pasos 3.7 y 3.8.

**3.2. Levantar los servicios**
```bash
docker compose up -d
docker compose ps
```
Deben aparecer cinco servicios en estado `Up`: `postgres`, `n8n`, `pgvector`, `api-lab` y `adminer`. `postgres`, `pgvector` y `n8n` tienen chequeo de salud: n8n parte solo cuando las dos bases están `healthy`, así que el primer arranque puede tardar uno o dos minutos. `adminer` es un visor web de la base en http://localhost:8080 (Sistema PostgreSQL · Servidor `pgvector` · Usuario `lab` · Contraseña: `PGVECTOR_PASSWORD` · Base `lab_rag`); solo escucha en el propio equipo. Puertos usados: 5690 (n8n), 5691 (ERP simulado), 15432 (pgvector) y 8080 (adminer). Si ya tienes el laboratorio del curso encendido, deténlo antes, porque usa los mismos puertos.

**3.3. Crear las tablas**
```bash
docker compose exec -T pgvector psql -U lab -d lab_rag -v ON_ERROR_STOP=1 < schema.sql
```
Crea `kb_reclamos_calbuco`, `reclamos`, `registro_logs` y `facturas` (con cuatro facturas simuladas). Se puede repetir sin borrar datos. `Grupo_Uno_MaestroFacturas.json` hace lo mismo con las facturas desde n8n; solo se necesita si la base ya existía.

**3.4. Crear las credenciales en n8n** (http://localhost:5690 → Credentials → Create), con estos nombres exactos:

| Nombre | Tipo | Datos |
|---|---|---|
| `Postgres pgvector (lab_rag)` | Postgres | Host `pgvector` · Port `5432` · Database `lab_rag` · User `lab` · Password: `PGVECTOR_PASSWORD` del `.env` · SSL `disable` |
| `Gemini real (AI Studio)` | Header Auth | Name `x-goog-api-key` · Value: tu clave de Google AI Studio |
| `Groq account` | Groq | Tu clave de Groq |
| `Lab API Key (X-API-Key)` | Header Auth | Name `X-API-Key` · Value: `API_KEY_LAB` del `.env` |
| `Token webhook Calbuco` | Header Auth | Name `X-Webhook-Token` · Value: el `WEBHOOK_TOKEN` del `.env` |
| `Gmail Calbuco (prueba)` | Gmail OAuth2 | Client ID y Client Secret de tu proyecto de Google Cloud; luego **Sign in with Google** con la cuenta del buzón |

**3.5. Cargar la base de conocimiento.** Import from File → `base-conocimiento/Grupo_Uno_CargaBaseConocimiento.json` → asigna las credenciales en `Generar embedding`, `Guardar en kb_reclamos_calbuco` y `Verificar carga` → **Execute workflow**. `Verificar carga` debe mostrar 13 filas (KB-01 a KB-13) con 3072 dimensiones.

**3.6. Importar y publicar los workflows, en este orden**
1. `Grupo_Uno_RegistroLog.json` → credencial Postgres en `Insertar en registro_logs` → **Publish**. Copia su ID (la parte de la URL después de `/workflow/`).
2. `Grupo_Uno_ErrorWorkflow.json` → credencial Postgres en `Registrar falla en registro_logs` → **Publish**.
3. `Grupo_Uno_AgenteFinal.json` → en `0. Parámetros` pega el ID del paso 1 en `LOG_WF_ID` y escribe en `CORREO_FINANZAS`, `CORREO_CUENTAS_POR_PAGAR` y `CORREO_ADQUISICIONES` los buzones que recibirán los avisos internos (pueden ser el mismo) → asigna las credenciales de la tabla 3.4 en sus nodos (webhook, embedding, búsqueda, Groq, herramienta ERP, duplicado, facturas, guardado y los tres nodos de Gmail: `Gmail Trigger (reclamos)`, `13G. Responder por Gmail (mismo hilo)` y `16B. Avisar al área por Gmail`) → **Settings → Error Workflow = Grupo_Uno_ErrorWorkflow** → **Publish**.

**3.7. Iniciar el túnel** (en otra ventana de la Terminal, y dejarla abierta)
```bash
ngrok config add-authtoken <tu authtoken de ngrok>
ngrok http --url=https://<tu-dominio>.ngrok-free.dev 5690
```

**3.8. Comprobar desde fuera**
```bash
source .env
curl -s -o /dev/null -w '%{http_code}\n' -X POST "$URL_PUBLICA/webhook/calbuco-reclamos-final" -H 'Content-Type: application/json' -d '{}'
```
Debe responder `403` (falta el token). La prueba completa está en la sección 4.

## 4. Uso

**Por correo.** Un proveedor escribe a la casilla de reclamos (en el laboratorio, `claudiachangbarahona@gmail.com`). El Gmail Trigger revisa Recibidos cada minuto y lee todos los correos nuevos, menos los que envía la propia casilla. Si es un reclamo, responde en el mismo hilo con el número de caso. Si no lo es, queda registrado como «Fuera de alcance» y no se responde. Si el caso quedó asignado o pasa a una persona, el área responsable recibe un aviso interno por correo con el número de caso y el motivo, y `registro_logs` anota el paso `aviso_area`.

**Por webhook** (pruebas, Postman u otros sistemas):
```bash
source .env
curl -X POST "$URL_PUBLICA/webhook/calbuco-reclamos-final" \
  -H 'Content-Type: application/json' -H "X-Webhook-Token: $WEBHOOK_TOKEN" \
  -d '{"message_id":"DEMO-01","thread_id":"THR-DEMO-01","from":"facturacion@p102.cl","asunto":"Diferencia en F-911","cuerpo":"Somos Suministros Técnicos P-102 Ltda. El total de la factura F-911 por $773.500 no coincide con lo registrado. Les pedimos revisar el importe."}'
```
Resultado: `estado` «Pendiente de revisión humana», `area_responsable` «Finanzas», `motivo_derivacion` «Regla de negocio: diferencia de importe (decide Finanzas)», con la evidencia (fragmentos de la base de conocimiento, consulta al ERP) en el campo `evidencia`. El caso queda en `reclamos` y sus pasos en `registro_logs`:
```bash
docker compose exec -T pgvector psql -U lab -d lab_rag \
  -c "SELECT caso_id, paso, dato_clave, creado_en FROM registro_logs WHERE caso_id = 'DEMO-01' ORDER BY id;"
```
Cada `message_id` se procesa una sola vez: repetirlo responde 409. Para otra prueba usa un `message_id` y un `thread_id` nuevos.

**Falla provocada para la demo.** Un reclamo con un monto sobre $1.000.000 (por ejemplo «Somos P-101. Consultamos el estado de la factura F-930 por $1.850.000») recibe respuesta, y luego el nodo `15. Detener por regla de negocio` detiene el flujo: el Error Workflow registra «falla de decisión del negocio» con el mismo `caso_id` en `registro_logs`. Evidencia: `evidencias/Grupo_Uno_ErrorWorkflow_ejecucion_562.png` y `Grupo_Uno_RegistroLog_ejecucion_556.png` (ejecuciones de la prueba PE-03).

**Pruebas.** Con los workflows publicados:
```bash
python3 pruebas/Grupo_Uno_ejecutar_pruebas.py
```
Corre 14 pruebas (diez funcionales, tres de error y una de seguridad) con 25 segundos entre cada una, y guarda las respuestas y un resumen en `pruebas/corrida_<fecha>/`. El resultado esperado está escrito antes de ejecutar en `pruebas/Grupo_Uno_bateria_final.json`. Última corrida: 19-12-2026, 14 de 14 coinciden por la URL pública (`pruebas/corrida_20261219-135840/`); la del 16-12-2026 también dio 14 de 14. La prueba real por Gmail (PG-01) está en `pruebas/gmail_20261216/` y se repitió el 19-12 con un correo real: el proveedor recibió respuesta en el mismo hilo a los 39 segundos y Cuentas por Pagar el aviso interno a los 36 (`evidencias/Grupo_Uno_PG-01_respuesta_proveedor_19-12.png` y `evidencias/Grupo_Uno_GM-02_aviso_interno_19-12.png`).

## 5. Limitaciones

- **ERP y facturas simulados.** El ERP es el `api-lab` del curso y solo tiene datos de proveedores del caso. Las facturas se verifican contra la tabla `facturas`, con los cuatro documentos del Caso D; su estado «registrada» es un supuesto. El agente no lee el contenido de los adjuntos.
- **El nombre del proveedor no coincide entre fuentes.** El ERP del curso llama «Ferretería Andes» a P-101 y las facturas, «Servicios Industriales P-101 SpA». El agente compara por código.
- **Límite de Groq.** El plan gratuito permite 8.000 tokens por minuto y cada correo usa entre 2.200 y 4.800. Hay reintentos (3, cada 5 segundos), pero varios correos seguidos pueden agotar el límite; en las pruebas se separan por 25 segundos.
- **Pertinencia de la búsqueda comprobada con pocos casos.** En las corridas del 16-12 y del 19-12-2026 los reclamos quedaron entre 0,245 y 0,316 de distancia y la publicidad en 0,424, con el umbral en 0,38. Son 13 fragmentos y 14 pruebas.
- **La casilla debe ser solo para reclamos.** El agente lee todo lo que llega a Recibidos y envía el texto a Gemini y Groq. No se debe conectar a un correo personal. Los correos que caen en Spam no se procesan.
- **Gmail en modo de prueba.** La credencial OAuth vence cada 7 días mientras la app de Google Cloud esté en modo de prueba, y hay que reconectarla antes de la demo. Un correo duplicado no recibe una segunda respuesta.
- **Memoria por hilo en memoria de n8n.** La memoria del agente (últimos 5 mensajes por hilo) se pierde si se reinicia el contenedor de n8n.
- **Clasificación de errores del ERP por texto.** El agente detecta el error del ERP leyendo el texto de la respuesta de la herramienta, no un código HTTP estructurado. Funciona con el simulador, pero es una mejora pendiente.
- **Las respuestas enviadas no quedan en la base.** El agente responde al proveedor por Gmail en el mismo hilo, pero el texto y el estado del envío no se guardan, y registro_logs no tiene el número de ejecución de n8n. Ambos están planificados (tabla respuestas y columna execution_id), siguiendo el modelo de referencia del curso.
- **Avisos internos a un buzón de prueba.** Los tres correos de área de `0. Parámetros` apuntan hoy al mismo buzón de prueba; en producción serían los de cada área. Si Gmail falla al enviar el aviso, no se reintenta: queda anotado en `registro_logs` como «no se pudo avisar».
- **Túnel en el equipo del grupo.** La URL pública existe solo mientras el equipo, Docker y ngrok estén encendidos.
- **Primera ejecución lenta.** Después de reiniciar n8n, el primer caso tardó más de un minuto; los siguientes, entre 4 y 10 segundos.
- **Estado al 19-12-2026.** La batería por la URL pública (14 de 14), la prueba real por Gmail y la revisión cruzada de la instalación se confirmaron el 19-12-2026: Makarena y Andrea siguieron la sección 3 y levantaron n8n sin dudas. Queda ensayar la demo y grabar el video. El estado está en el backlog del sprint.
