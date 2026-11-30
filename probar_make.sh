#!/usr/bin/env bash
# Prueba del escenario "Hablemos, Alicia" (~30 créditos de Make). Uso: ./probar_make.sh
set -u
HOOK="https://hook.us2.make.com/4il9h76rk5b4xd6awl519salgdc8fw84"
T="xsdSCooe"          # token del equipo A (Roomies)
D="prueba-$(date +%s)" # dispositivo de prueba
SB="https://lrxadwmyonzfrijreurf.supabase.co/rest/v1/rpc"
ANON="eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxyeGFkd215b256ZnJpanJldXJmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYwMjExNjEsImV4cCI6MjExMTU5NzE2MX0.CTSuwHAnc3oLGaO8cu0swX7uOmJTS4fqeqkDz9dQK5I"
p() { echo; echo "── $1"; }

p "0a) liberar el equipo A (cada corrida usa un 'celular' nuevo y el anterior lo dejó ocupado)"
curl -sS -X POST "$HOOK" --data-urlencode "k=utYkG9I3DhXq" --data-urlencode "cmd=liberar" --data-urlencode "t=$T"; echo

p "0b) iniciar el juego en Supabase (gratis)"
curl -sS -X POST "$SB/control" -H "apikey: $ANON" -H "Authorization: Bearer $ANON" -H "Content-Type: application/json" \
  -d '{"p_k":"utYkG9I3DhXq","p_cmd":"iniciar"}'; echo

p "1) join (debe regresar equipo A, círculo Roomies e historial)"
curl -sS -X POST "$HOOK" --data-urlencode "accion=join" --data-urlencode "t=$T" --data-urlencode "d=$D"; echo

p "2) primer mensaje (rompehielos)"
curl -sS -X POST "$HOOK" --data-urlencode "accion=msg" --data-urlencode "t=$T" --data-urlencode "d=$D" \
  --data-urlencode "m=aliii q onda, ya no te vemos en el depa jaja todo bien?"; echo

p "3) mensaje inmediato (debe regresar code=cooldown)"
curl -sS -X POST "$HOOK" --data-urlencode "accion=msg" --data-urlencode "t=$T" --data-urlencode "d=$D" --data-urlencode "m=hola?"; echo

echo; echo "   esperando 27 s por el cooldown…"; sleep 27
p "4) segundo mensaje (reflejo empático)"
curl -sS -X POST "$HOOK" --data-urlencode "accion=msg" --data-urlencode "t=$T" --data-urlencode "d=$D" \
  --data-urlencode "m=te noto cansada y como que cargas algo, no tienes que contarnos nada, solo queremos que sepas que aquí estamos"; echo

p "5) otro celular con el mismo QR (debe regresar code=dispositivo)"
curl -sS -X POST "$HOOK" --data-urlencode "accion=join" --data-urlencode "t=$T" --data-urlencode "d=otro-cel"; echo

p "6) token falso (debe regresar code=token)"
curl -sS -X POST "$HOOK" --data-urlencode "accion=join" --data-urlencode "t=nope" --data-urlencode "d=$D"; echo
