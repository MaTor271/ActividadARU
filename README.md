# Hablemos, Alicia — paquete del proyecto

| Archivo | Para qué |
|---|---|
| `ALICIA.md` | Perfil e instrucción de sistema para Gemini. Súbelo a Firebase con `subir_prompt.sh` |
| `ARQUITECTURA.md` | ADR-001 + diseño del sistema: datos, API, módulos de Make, fórmulas, parámetros, pruebas |
| `chat.html` | Chat estilo WhatsApp de cada equipo (`chat.html?t=TOKEN`) |
| `tv.html` | Pantalla del salón |


| `probar_make.sh` | Prueba del escenario de Make (~30 créditos) |

## Puesta en marcha (orden)
1. Firebase: crea el proyecto y la Realtime Database → pega las reglas → importa el seed → cambia los 4 `CAMBIA_TOKEN_*` por cadenas aleatorias.
2. Copia el secreto de la base (Configuración › Cuentas de servicio › Secretos de base de datos) **solo en Make**.
3. Ejecuta `DB_URL=... DB_SECRET=... ./subir_prompt.sh ALICIA.md`.
4. Make: arma «Alicia» y «Control» según `ARQUITECTURA.md` §6–7.
5. Rellena `CONFIG` en `chat.html` y `tv.html` → súbelos a GitHub Pages.
6. QR: uno por token → `https://TU_USUARIO.github.io/REPO/chat.html?t=TOKEN`.
7. Prueba: `ARQUITECTURA.md` §9.
