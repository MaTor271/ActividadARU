# Hablemos, Alicia — Arquitectura y diseño del sistema

> **Implementación real (v2, construida en Make el 30/nov):** el estado privado de cada equipo vive en el **Data store de Make** (`Alicia · equipos`); **Supabase** (en lugar de Firebase, que pedía tarjeta) guarda el estado público para la TV y los chats, con Realtime y escritura solo vía funciones con llave. Chat y control comparten **un solo escenario y un solo webhook** (el plan gratis permite 2 escenarios activos). El moderador controla con el teclado en `tv.html?k=…`, que llama a Supabase directo (no Telegram); Telegram solo te manda avisos. El prompt se lee del registro `PROMPT`. Costo aproximado: **9 créditos por mensaje**, 5 por join y 2–3 por comando.

---

# ADR-001: Sincronización en tiempo real y fuente única de estado

**Estado:** Propuesto · **Fecha:** 2026-11-30 · **Decide:** José Jorge Bello

## Contexto
- 4 equipos (un celular cada uno) chatean con Alicia. Una TV muestra el estado de los 4 equipos. El moderador dispara eventos.
- **Requisitos no funcionales:** la TV y los eventos deben verse "sin delay visible" (menos de 1 s); hay unos 4 mensajes por minuto en total; dura 20 min; costo $0; tiempo de construcción de 7 h o menos.
- **Restricción importante:** GitHub Pages solo sirve archivos estáticos. **No hay CRUD ahí.** Los datos deben vivir en otro servicio.
- La latencia de Gemini (3 a 8 s) es inevitable. Se disimula en la interfaz con "escribiendo…".

## Decisión
1. **Firebase Realtime Database (RTDB) es la fuente única de estado.** La TV y los chats se **suscriben** (push por WebSocket del SDK). Make lee y escribe por REST con el secreto de la base de datos.
2. **La respuesta de Alicia viaja por la misma petición HTTP** (Make › *Webhook response*). Es privada y no se publica en RTDB.
3. **Google Sheets queda solo como bitácora (Log)** para el cierre y el escrito. No se usa como estado.
4. **El moderador controla todo por comandos de Telegram.** No hace falta `admin.html`.
5. **Frontend:** HTML + Tailwind por CDN + JavaScript módulo, sin build. Astro no aporta nada para 2 páginas.

## Opciones consideradas

### A · Make Data store + Google Sheets con polling
| Dimensión | Evaluación |
|---|---|
| Complejidad | Baja |
| Latencia de la TV | 3–60 s (gviz tiene caché; polling) |
| Costo | $0 |
| Fuente de verdad | **Dos** (Data store y Sheets): riesgo de estados duplicados |

### B · TV hace polling a un webhook de Make
| Dimensión | Evaluación |
|---|---|
| Complejidad | Baja |
| Latencia | 2–5 s |
| Costo | Cada consulta consume créditos (cerca de 700 en 20 min) |

### C · Firebase RTDB (elegida)
| Dimensión | Evaluación |
|---|---|
| Complejidad | Media (un servicio más) |
| Latencia | ~100–300 ms (push) |
| Costo | $0 (plan Spark) |
| Fuente de verdad | **Una**; escrituras atómicas a varias rutas con `PATCH` |

## Análisis de trade-offs
C añade un servicio, pero elimina el polling, da tiempo real de verdad y resuelve los estados duplicados con un único árbol de datos. Las reglas de seguridad permiten que los alumnos lean solo `/publico`, mientras que los chats, el prompt y las puntuaciones quedan privados. A habría sido más simple, pero viola el requisito de "sin delay visible".

## Consecuencias
- ✅ Los eventos aparecen al instante en la TV y en los 4 chats.
- ✅ Recargar la página no rompe nada: el chat se restaura desde el servidor.
- ⚠️ El secreto de la base de datos es un mecanismo heredado (sigue soportado). **Nunca lo pongas en el frontend.** Solo vive en Make.
- 🔁 Revisar después del juego: rota (cambia) el secreto.

---

# Diseño del sistema

## 1. Requisitos
**Funcionales**
1. Cada equipo se identifica **por su QR** (un token), no por la IA. Un equipo = un celular.
2. El equipo manda un mensaje → Alicia responde según su perfil y su nivel.
3. La confianza sube gradualmente con reglas deterministas; la IA solo clasifica.
4. La TV muestra nivel, corazones, "escribiendo…", eventos, reloj y red de apoyo X/4.
5. El moderador inicia el juego, dispara eventos, libera el chisme, reinicia y libera dispositivos.
6. Todo queda en la bitácora para el cierre.

**No funcionales:** la TV y los eventos se actualizan en menos de 1 s; respuesta de Alicia en menos de 10 s; si falla Gemini, el juego no se cae; no se puede escribir más de un mensaje cada 30 s por equipo.

## 2. Componentes

```
 Celular equipo (chat.html?t=TOKEN)          TV (tv.html)              Moderador (Telegram)
   │ POST form-urlencoded                       ▲ onValue(/publico)        │ /iniciar /diego ...
   │ ◄─ JSON {reply}                            │                          ▼
   ▼                                            │                 Make · Escenario «Control»
 Make · Escenario «Alicia» ──GET/PATCH──► Firebase RTDB ◄──────────────PATCH──┘
   │            │                                ▲ onValue(/publico) (eventos)
   │            └─► Gemini API (JSON)            └── chat.html
   ├─► Google Sheets (Log)
   └─► Telegram (avisos al moderador)
```

## 3. Modelo de datos (Firebase RTDB)

```jsonc
{
  "config": {                         // PRIVADO
    "prompt": "…contenido de ALICIA.md…",
    "escalada_fisica": true,
    "tokens": { "k7Qx2m": "A", "p9Lm4z": "B", "r3Tn8w": "C", "v6Hc1q": "D" },
    "equipos": {
      "A": { "circulo": "Roomies", "dato": "Llega y se encierra a hacer videollamada…" }
      // B, C, D
    }
  },
  "equipos": {                        // PRIVADO
    "A": {
      "confianza": 4, "nivel": 1, "turnos_en_nivel": 0, "turno": 0,
      "ultima_categoria": "", "cerrada": 0, "romper_count": 0,
      "e2_aplicado": false, "victoria": false,
      "ultimo_ts": 0, "ocupado": false, "ocupado_ts": 0, "device": "",
      "historial": [], "revelaciones": []
    }
  },
  "publico": {                        // LECTURA PÚBLICA
    "estado": "lobby",                // lobby | jugando | fin
    "inicio_ts": 0,
    "evento": { "id": "ninguno", "ts": 0 },
    "chisme_abierto": false,
    "equipos": {
      "A": { "circulo": "Roomies", "nivel": 1, "corazones": 1, "escribiendo": false, "victoria": false }
    }
  }
}
```

**Reglas de seguridad** (`database.rules.json`): todo cerrado, salvo la lectura de `/publico`. Make usa el secreto, que se salta las reglas.

**Ojo:** RTDB **no guarda arreglos vacíos ni `null`**. Por eso `historial` y `revelaciones` no existen hasta el primer mensaje. En Make léelos con `{{ifempty(eq.historial; emptyarray)}}`, y recorta el historial con `{{slice(add(H; "equipo: " + m; "alicia: " + respuesta); max(0; length(H) - 10))}}`, donde H es ese arreglo. El resultado son las últimas 12 líneas.

## 4. Contrato de la API (webhook «Alicia»)

`POST` con `application/x-www-form-urlencoded`. Es una "petición simple": no hay preflight de CORS.

| Campo | Valor |
|---|---|
| `accion` | `join` \| `msg` |
| `t` | Token del QR |
| `d` | ID del dispositivo (UUID guardado en `localStorage`) |
| `m` | Mensaje (solo en `msg`, 400 caracteres máximo) |

**Respuestas** (siempre con el header `Access-Control-Allow-Origin: *`):
```json
{ "ok": true,  "tipo": "join", "equipo": "A", "circulo": "Roomies", "historial": ["equipo: …", "alicia: …"] }
{ "ok": true,  "tipo": "msg",  "reply": "holaa || qué onda", "victoria": false, "cooldown": 30 }
{ "ok": false, "code": "token|dispositivo|no_jugando|ocupado|cooldown|victoria" }
```

**Cómo se evitan los equipos duplicados:**
1. El token se asigna en el QR → el equipo nunca lo decide la IA ni el alumno.
2. El primer dispositivo que hace `join` **reclama** el equipo (`device`). Otro celular con el mismo QR recibe `dispositivo`. Con `/liberar A` el moderador lo suelta.
3. `ocupado` + `ocupado_ts` impiden dos mensajes simultáneos del mismo equipo. Se autodesbloquea a los 45 s si algo falla.

## 5. Puntuación (determinista, calculada en Make)

**Escala de 0 a 30.** Inicio: **4**. Niveles: N1 0–7 · N2 8–15 · N3 16–23 · N4 24–30.

| Categoría | Base |
|---|---|
| reflejo_empatico, presencia_sin_condicion | +3 |
| pregunta_abierta, calidez | +2 |
| rompehielos | +1 |
| neutral | 0 |
| consejo_no_pedido, interrogatorio, prisa | −2 |
| juicio, ataque_pareja, ultimatum | −4 |
| burla, exponerla, romper_personaje | −5 |

**Pipeline del delta:**
1. `d = base + matiz` (no puede cambiar de signo; en `neutral` el matiz es 0).
2. `generico` y base > 0 → 0.
3. Misma categoría positiva que el turno anterior → `floor(d/2)` (rendimientos decrecientes).
4. `cerrada > 0` y d > 0 → como máximo +1.
5. Primer turno con `luna_de_miel` → −4 extra, una sola vez.
6. `raw = clamp(confianza + d, 0, 30)`.

**Puertas de nivel (gradualidad):**
- Se sube **máximo un nivel por mensaje**.
- Hace falta haber estado **2 turnos o más** en el nivel actual para subir. Si no se cumple, la confianza se topa en el techo del nivel (7/15/23).
- **Bajar no tiene puerta.** Perder confianza es fácil.

**Victoria:** el equipo ya estaba en N4 y la IA devuelve `acepta_ayuda = true`.

**Resultado:** el mínimo teórico es de unos **8 mensajes perfectos**; lo realista son 10 a 14. Con un cooldown de 30 s entran unos 18 mensajes en 11 minutos.

### Parámetros ajustables
| Parámetro | Valor | Efecto |
|---|---|---|
| `INICIO` | 4 | Confianza inicial |
| `UMBRALES` | 8 / 16 / 24 | Más altos = más difícil |
| `TURNOS_MIN_NIVEL` | 2 | Gradualidad |
| `COOLDOWN_S` | 30 | Ritmo |
| `PENALIZA_LUNA` | −4 | Fuerza del evento 2 |
| `CERRADA_TURNOS` | 2 | Castigo por romper el personaje, burla o exponerla |
| `HISTORIAL_MAX` | 12 líneas | Memoria de Alicia |
| Victoria colectiva | ≥ 2 de 4 | Meta del salón |

## 6. Escenario de Make «Alicia» (un mensaje)

| # | Módulo | Qué hace |
|---|---|---|
| 1 | Webhooks › Custom webhook | Recibe `accion, t, d, m` |
| 2 | HTTP › GET `{{DB}}/.json?auth={{SECRET}}` | Lee **todo** el árbol (pesa menos de 50 KB). Una sola lectura |
| 3 | Tools › Set multiple variables | `team`, `eq`, `pub`, `cfg` y **`guard`** (ver abajo) |
| 4 | Router (3 rutas, excluyentes por `guard`) | `join` · `ok` · error |
| 4a | *(join)* HTTP PATCH raíz → Webhook response | Reclama `device`; devuelve círculo e historial |
| 4b | *(error)* Webhook response | `{ok:false, code: guard}` |
| 5 | *(ok)* HTTP PATCH raíz | `equipos/T/ocupado=true`, `ocupado_ts`, `publico/equipos/T/escribiendo=true` |
| 6 | JSON › Create JSON (entrada) | `{estado, historial, mensaje}` (sección 15 de ALICIA.md) |
| 7 | JSON › Create JSON (petición a Gemini) | `systemInstruction = cfg.prompt`, `contents[0].parts[0].text = {{6.json}}` |
| 8 | HTTP › POST Gemini | **Error handler › Resume** con la salida de respaldo |
| 9 | JSON › Parse JSON | `{{8.data.candidates[1].content.parts[1].text}}` |
| 10 | Tools › Set multiple variables | Puntuación (sección 5) |
| 11 | JSON › Create JSON (actualización) | Objeto multirruta |
| 12 | HTTP › PATCH raíz | Guarda estado privado y público **en una sola escritura atómica** |
| 13 | Router | a) Webhook response · b) Sheets › Add row · c) Telegram (con filtro) |

**Fórmula `guard`** (módulo 3). Se evalúa en orden, así que las rutas nunca se pisan:
```
if(!team; "token";
 if(eq.device != "" & eq.device != d; "dispositivo";
  if(accion = "join"; "join";
   if(pub.estado != "jugando"; "no_jugando";
    if(eq.victoria; "victoria";
     if(eq.ocupado & (now - eq.ocupado_ts) < 45000; "ocupado";
      if((now - eq.ultimo_ts) < 30000; "cooldown"; "ok")))))))
```
*(En Make: `{{if(...)}}`, `now` como `{{formatDate(now; "x")}}` para tener milisegundos, y comparaciones con los operadores del editor de fórmulas.)*

**Salida de respaldo** (Resume en el módulo 8): `{"categoria":"neutral","matiz":0,"generico":false,"respuesta":"perdón se me trabó el cel 😅 || ¿qué decías?","revelacion":null,"acepta_ayuda":false,"agresion":false,"riesgo_real":false,"razon":"fallo de API"}`.

**Filtro de aviso por Telegram (13c):** cambió el nivel, **o** `d ≤ −4`, **o** `agresion`, **o** `riesgo_real`, **o** victoria.

**Ajustes del escenario:** *Sequential processing* **desactivado**: los 4 equipos corren en paralelo y cada uno escribe solo su propia rama.

## 7. Escenario de Make «Control» (Telegram)

| # | Módulo | Qué hace |
|---|---|---|
| 1 | Telegram Bot › Watch updates | Recibe los comandos |
| 2 | Filtro | `chat.id = TU_ID` (nadie más puede controlar) |
| 3 | Set variables | `cmd`, `arg` |
| 4 | Router por `cmd` → HTTP PATCH raíz → Telegram "✅" | Una ruta por comando |

| Comando | Qué escribe en RTDB |
|---|---|
| `/iniciar` | `publico/estado = jugando`, `inicio_ts = now` |
| `/diego` | `publico/evento = {id: diego_pregunta, ts}` |
| `/chisme` | `publico/chisme_abierto = true` |
| `/luna` | `publico/evento = {id: luna_de_miel, ts}` |
| `/calma` | `publico/evento = {id: ninguno, ts}` |
| `/fin` | `publico/estado = fin` |
| `/reset` | Valores por defecto en `equipos/*` y `publico/*` |
| `/liberar A` | `equipos/A/device = ""` |
| `/estado` | GET `equipos` → te responde un resumen |

Nota: un bot de Telegram solo tiene un webhook. «Control» lo usa para *recibir*; «Alicia» solo *envía* avisos con el mismo bot, y eso no choca.

## 8. Modos de fallo

| Fallo | Detección | Respuesta |
|---|---|---|
| Gemini lento o con error | Error handler | Respuesta de respaldo; la confianza no cambia |
| Make cae antes de responder | `fetch` sin JSON, o timeout de 45 s | El chat muestra "se me trabó el cel"; el mensaje vuelve al input |
| `ocupado` se queda trabado | `ocupado_ts` | Se libera solo a los 45 s |
| Alguien abre un QR ajeno | `device` | Recibe "equipo abierto en otro celular" |
| Se cae la red de la uni | — | Mago de Oz: respondes tú y mueves los corazones en la consola de Firebase |

## 9. Plan de pruebas
1. **AI Studio:** 15 mensajes de prueba (rompehielos, empáticos, juicios, intento de romper el personaje, mixtos). Revisa categoría, matiz y tono.
2. **Make con `curl`:** `join` → `msg` ×3 → revisar RTDB y Sheets.
3. **4 pestañas** con tokens distintos, más una pestaña duplicada (debe rechazarse).
4. **Simulacro de 11 minutos** con `/iniciar`, `/diego`, `/chisme`, `/luna`, `/fin`. Calibrar umbrales.
