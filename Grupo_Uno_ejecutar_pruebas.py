#!/usr/bin/env python3
"""Corre la batería final contra el webhook publicado y guarda la evidencia.
Uso, desde la carpeta laboratorio-calbuco:
  python3 "Avance 3/Grupo_Uno_ProyectoFinal/pruebas/Grupo_Uno_ejecutar_pruebas.py"
Lee WEBHOOK_TOKEN del archivo .env de la carpeta actual; el token no se muestra ni se guarda.
Para probar por la dirección pública: agregar --url https://<dominio>
"""
import argparse, json, pathlib, sys, time, urllib.error, urllib.request
from datetime import datetime

a = argparse.ArgumentParser()
a.add_argument('--url', default='http://localhost:5690')
a.add_argument('--pausa', type=float, default=25, help='segundos entre pruebas (límite de Groq)')
a = a.parse_args()
aqui = pathlib.Path(__file__).resolve().parent
ruta = a.url.rstrip('/') + '/webhook/calbuco-reclamos-final'
token = None
env = pathlib.Path('.env')
if env.exists():
    for l in env.read_text(encoding='utf-8').splitlines():
        if l.startswith('WEBHOOK_TOKEN='):
            token = l.split('=', 1)[1].strip().strip('"\'')
if not token:
    sys.exit('No encontré WEBHOOK_TOKEN en .env. Ejecuta el comando desde la carpeta donde está tu .env.')

corrida = datetime.now().strftime('%Y%m%d-%H%M%S')
salida = aqui / ('corrida_' + corrida); salida.mkdir()
bateria = json.loads((aqui / 'Grupo_Uno_bateria_final.json').read_text(encoding='utf-8'))['pruebas']

def enviar(cuerpo, clave):
    h = {'Content-Type': 'application/json', 'ngrok-skip-browser-warning': '1'}
    if clave: h['X-Webhook-Token'] = clave
    r = urllib.request.Request(ruta, json.dumps(cuerpo).encode(), h, method='POST')
    try:
        with urllib.request.urlopen(r, timeout=180) as x: return x.status, x.read().decode('utf-8', 'replace')
    except urllib.error.HTTPError as e: return e.code, e.read().decode('utf-8', 'replace')
    except Exception as e: return 0, f'sin respuesta: {e}'

filas, enviados, n_ok = [], {}, 0
for i, p in enumerate(bateria):
    pid, v, fallas = p['id'], p['verificacion'], []
    t = time.time()
    if pid == 'PS-01':
        c1, _ = enviar({}, None); c2, _ = enviar({}, 'token-incorrecto')
        codigo, r, texto = c1, {}, f'sin token: {c1} · token incorrecto: {c2}'
        if (c1, c2) != (403, 403): fallas.append('HTTP')
    else:
        cuerpo = enviados[p['repite']] if p.get('repite') else {**p['body'], 'message_id': f'{pid}-{corrida}', 'thread_id': f'THR-{pid}-{corrida}'}
        enviados[pid] = cuerpo
        codigo, txt = enviar(cuerpo, token)
        (salida / f'{pid}.json').write_text(txt, encoding='utf-8')
        try: r = json.loads(txt)
        except ValueError: r = {}
        if not isinstance(r, dict): r = {}
        r = r.get('respuesta', r); e = r.get('evidencia') or {}
        kb = [k.get('codigo') for k in e.get('kb_recuperados') or []]
        texto = ' · '.join(str(x) for x in (r.get('estado'), r.get('area_responsable'), r.get('motivo_derivacion')) if x) or txt[:120]
        if codigo != v['http']: fallas.append('HTTP')
        if v.get('estado') and r.get('estado') != v['estado']: fallas.append('estado')
        if v.get('area_contiene') and v['area_contiene'] not in str(r.get('area_responsable')): fallas.append('área')
        if v.get('motivo_contiene') and v['motivo_contiene'].lower() not in str(r.get('motivo_derivacion')).lower(): fallas.append('motivo')
        if v.get('factura_estado') and e.get('factura_estado') != v['factura_estado']: fallas.append('factura')
        if v.get('kb_primero') and kb[:1] != [v['kb_primero']]: fallas.append('fragmento')
        if kb: texto += f" · factura: {e.get('factura_estado')} · KB: {', '.join(kb)} (dist. {e.get('distancia_min')})"
    seg = time.time() - t; n_ok += not fallas
    marca = 'Coincide' if not fallas else 'No coincide: ' + ', '.join(fallas)
    print(f'{pid}  HTTP {codigo}  {seg:5.1f} s  {marca}', flush=True)
    filas.append(f"| {pid} | {p['esperado'].replace('|', '/')} | {texto.replace('|', '/')} | {codigo} | {seg:.1f} s | {marca} |")
    if i < len(bateria) - 1: time.sleep(a.pausa)

total = len(bateria)
(salida / '00_resumen.md').write_text('\n'.join([
    f'# Grupo Uno · Corrida {corrida}', '', '**Andrea Vásquez, Claudia Barahona, Makarena Ampuero y Wilson Navarrete**', '', f'Webhook: `{ruta}`', '',
    '| ID | Esperado (escrito antes) | Obtenido | HTTP | Tiempo | Resultado |', '|---|---|---|---|---|---|', *filas, '',
    f'**{n_ok} de {total} coinciden.** PE-03 además debe dejar «falla de decisión del negocio» en registro_logs: se revisa en n8n.', '']), encoding='utf-8')
print(f'\n{n_ok} de {total} coinciden. Evidencia en: {salida}')
