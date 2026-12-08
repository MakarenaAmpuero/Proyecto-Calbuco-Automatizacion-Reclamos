
# Avance 1: Andrea Vásquez, Claudia Barahona, Makarena Ampuero y Wilson Navarrete

## Mi proceso

Automatizar la recepción, clasificación y derivación de los reclamos de proveedores que llegan por correo al área de Adquisiciones de Calbuco, para que cada reclamo quede registrado y con un área responsable, reduciendo los tiempos de gestión manual y evitando esperas de hasta un día hábil para su asignación.

## Contenido de la entrega

### 1. Análisis AS-IS y TO-BE

Carpeta: `1_analisis`

Archivos:
- `ASIS-Calbuco.png`
- `TO-BE CALBUCO versión automatizada.png`

El AS-IS muestra el proceso manual actual: la analista recibe y revisa cada correo, busca antecedentes en la planilla de control y deriva el reclamo al área correspondiente. El proceso toma aproximadamente 12 minutos por reclamo. Considerando 180 reclamos mensuales, representa 36 horas de trabajo al mes y puede tardar hasta un día hábil en asignar un responsable.

El TO-BE presenta el flujo automatizado mediante n8n. Gmail activa el proceso y un motor de IA extrae y estructura los datos en formato JSON. Posteriormente, se validan los antecedentes y se filtran los correos que no corresponden a reclamos. El sistema consulta BD/ERP para verificar si el caso existe y responder automáticamente su estado o, si es nuevo, registrarlo y derivarlo hacia el Departamento de Cuentas por Pagar o el Departamento de Finanzas, según el tipo de reclamo.

Adquisiciones se mantiene como área receptora y responsable de gestionar la información incompleta o ambigua. La intervención humana (HITL) también contempla las excepciones de consulta y la resolución del reclamo en el área correspondiente.

### 2. Matriz de priorización

Se evaluaron tres oportunidades de automatización:

- **Oportunidad A – Reclamos (Caso D):** puntaje de 13/20, riesgo operativo 4/5 (alto). Beneficio neto estimado de $204.600 mensuales en el escenario 80/20, payback de 4,6 meses y ROI a 12 meses de 158,4 %.
- **Oportunidad B – Validación de Facturas y OC:** puntaje de 12/20, riesgo operativo 4/5 (alto). Beneficio neto estimado de $184.333 mensuales, payback de 7,9 meses y ROI de 52,6 %.
- **Oportunidad C – Consultas de Estado de Pedidos:** puntaje de 12/20, riesgo operativo 2/5 (bajo). Beneficio neto estimado de $119.000 mensuales, payback de 5,0 meses y ROI de 138,0 %.

Se seleccionó la Oportunidad A (Reclamos) por obtener el mayor puntaje de priorización y presentar el mejor retorno estimado a 12 meses y el menor plazo de recuperación. Sus riesgos se mitigan mediante validaciones, manejo de excepciones e intervención humana.

La matriz y la evaluación económica se encuentran en la hoja compartida del grupo.

### 3. Arquitectura lógica

Carpeta: `2_arquitectura`

Archivo:
- `Arquitectura lógica Calbuco.pdf`

El documento incluye el diagrama de arquitectura y su descripción.

Las principales decisiones de diseño son:

- **Disparador:** recepción de correos desde Gmail mediante un trigger de n8n.
- **Procesamiento inteligente:** motor de IA configurado con temperatura 0 y una base de conocimiento para extraer metadatos y adjuntos, clasificar solicitudes y estructurar la información en JSON. Ante fallos de extracción se contempla una alerta a TI.
- **Validación de entrada:** doble filtro para comprobar la integridad y completitud de los datos y determinar si el correo corresponde a un reclamo. Los casos incompletos se derivan a revisión humana (HITL).
- **Filtro de pertinencia:** los correos que no corresponden a reclamos se notifican al departamento correspondiente y se cierra el flujo.
- **Consulta de antecedentes:** verificación de la existencia del caso en BD/ERP mediante folio, RUT o proveedor.
- **Gestión de errores HTTP:**
  - `401`: alerta a TI para revisar las credenciales.
  - `404`: revisión de antecedentes cuando no existe coincidencia en ERP.
  - `429` y `500`: reintentos controlados cuando corresponda y escalamiento si las fallas persisten.
- **Diferenciación de casos:** después de una consulta exitosa (`200 OK`), se distingue entre casos existentes, cuya información de estado puede responderse automáticamente, y casos nuevos que requieren registro y derivación.
- **Enrutamiento:** los reclamos se derivan según su tipo al Departamento de Cuentas por Pagar (estado y registro de documentos) o al Departamento de Finanzas (diferencias de importe).
- **Trazabilidad y cierre:** registro de la resolución en BD/ERP y notificación final al proveedor, contemplando reintentos y alertas ante fallas de registro o envío.

### 4. Comparación Make y n8n

Carpeta: `3_comparacion`

Archivo:
- `Make_vs_n8n`

Se compararon ambas plataformas considerando sus capacidades de integración, flexibilidad, costos, control y mantenimiento.

Se recomienda n8n autoalojado en Docker, bajo el supuesto de que Calbuco dispone de personal de TI para administrar el servidor, gestionar credenciales y mantener la infraestructura. Esta recomendación podría cambiar si la organización no cuenta con soporte técnico o prioriza una plataforma administrada que reduzca la carga de mantenimiento.

### 5. Workflow API + webhook de Calbuco

Carpeta: `4_workflow`

Archivo:
- `Nombre_Apellido_WorkflowCalbuco.json`

El workflow fue exportado para su importación en n8n y revisado para evitar la exposición de credenciales o claves del laboratorio (sin `lab-key`).

**Evidencias de ejecución:**

- **01–02:** ejecución de la colección en Postman Runner: 10 de 10 pruebas aprobadas y 0 errores.
- **03:** OC-9102 → Aprobado.
- **04:** Factura 4521 → Pendiente.
- **05:** Documento corrupto → Contingencia por datos incompletos o proveedor no vigente.
- **06:** Caso borde de $500.000 → Aprobado, ya que el monto no supera el umbral.
- **07:** Proveedor con límite de solicitudes (429) → Contingencia: no se pudo consultar al proveedor.
- **08:** prueba del reintento. Cada envío con el proveedor P-500 suma tres consultas GET en el registro de la API (4 → 7 → 10), lo que confirma el funcionamiento de Retry On Fail.
- **09–11:** workflow publicado en n8n y ejecuciones por la ruta normal y por la ruta de falla de consulta.

**Reflexión sobre los reintentos**

Los errores 429 y 500 pueden ser transitorios, por lo que se recomienda aplicar reintentos controlados. Si el error 429 corresponde a una cuota agotada o el error 500 persiste, se debe registrar la incidencia y derivarla a revisión técnica.

El error 401 requiere verificar y corregir las credenciales, mientras que el error 404 requiere revisar los antecedentes consultados. Reintentar sin corregir estas causas genera solicitudes innecesarias.

## Cómo probar el workflow

1. En la carpeta `laboratorio-calbuco`, iniciar los servicios mediante:

   `docker compose up -d`

2. Verificar con `docker compose ps` que los servicios `api-lab`, `n8n` y `postgres` estén activos.

3. Abrir n8n en:

   `http://localhost:5690`

4. Importar el JSON desde **Workflows → Import from File**.

5. Crear una credencial **Header Auth** con la clave del laboratorio (la credencial no se incluye en el JSON), asignarla al nodo "Consultar proveedor" y publicar el workflow.

6. En Postman, importar `laboratorio-calbuco.postman_collection.json` y ejecutar la colección mediante Runner. También se puede enviar cada documento al webhook `/webhook/calbuco-documento`.

La colección debe completar las 10 pruebas correctamente.

## Adaptación a mi proyecto

El workflow de Calbuco sigue el patrón recibir, consultar, decidir y responder, que se reutilizará como base para el proyecto de gestión de reclamos de proveedores.

El Webhook será reemplazado por un disparador de Gmail que recibirá los correos del buzón de reclamos. Un motor de IA extraerá, clasificará y estructurará los datos en formato JSON.

Se mantendrá la validación de datos y se incorporará un filtro para identificar y derivar los correos que no correspondan a reclamos. La consulta externa se realizará mediante la API del ERP y la base de datos, reemplazando la regla de aprobación por monto por reglas de clasificación y derivación según el tipo de reclamo.

El manejo de errores contempla alertas a TI ante errores 401, revisión de antecedentes ante errores 404 y reintentos controlados para errores 429 y 500, con escalamiento cuando las fallas persistan.

Los casos existentes permitirán consultar y responder automáticamente su estado. Los casos nuevos serán registrados y derivados al Departamento de Cuentas por Pagar (estado y registro de documentos) o al Departamento de Finanzas (diferencias de importe).

Adquisiciones mantendrá la responsabilidad de gestionar la información incompleta o ambigua. Las decisiones sobre ajustes de importes, aceptación o rechazo de reclamos y su resolución definitiva permanecerán bajo responsabilidad humana.

## Qué no pude completar

Nada. Se completaron los entregables y las pruebas correspondientes al Avance 1.

