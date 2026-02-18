#!/usr/bin/env bash
# העלאת קבצי תרגום (he.json, en.json, ar.json) ל-Supabase Storage ב-bucket 'translations'
# ועדכון גרסאות בטבלת translation_versions.
# דורש: SUPABASE_URL ו-SUPABASE_SERVICE_ROLE_KEY ב-backend/.env (או במשתני סביבה).
# הרצה: ./scripts/upload-translations.sh

set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/backend/.env"
TRANSLATIONS_DIR="$ROOT/packages/delivery_common/assets/translations"

if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_SERVICE_ROLE_KEY" ]; then
  if [ -f "$ENV_FILE" ]; then
    echo "טוען SUPABASE_URL ו-SUPABASE_SERVICE_ROLE_KEY מ-backend/.env"
    while IFS= read -r line; do
      [[ $line =~ ^#.*$ ]] && continue
      if [[ $line =~ ^SUPABASE_URL=(.*)$ ]]; then
        export SUPABASE_URL="${BASH_REMATCH[1]//\"}"
      elif [[ $line =~ ^SUPABASE_SERVICE_ROLE_KEY=(.*)$ ]]; then
        export SUPABASE_SERVICE_ROLE_KEY="${BASH_REMATCH[1]//\"}"
      fi
    done < "$ENV_FILE"
  fi
fi

if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_SERVICE_ROLE_KEY" ]; then
  echo "Error: SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY must be set (or in backend/.env)"
  exit 1
fi

# Strip trailing slash
SUPABASE_URL="${SUPABASE_URL%/}"
BUCKET="translations"

echo ">>> יוצר bucket $BUCKET (אם לא קיים)..."
HTTP=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$SUPABASE_URL/storage/v1/bucket" \
  -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" \
  -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
  -H "Content-Type: application/json" \
  -d "{\"name\":\"$BUCKET\",\"public\":true}" 2>/dev/null || true)
# 200 = created, 409 = already exists
if [ "$HTTP" != "200" ] && [ "$HTTP" != "409" ]; then
  echo "Warning: bucket create returned HTTP $HTTP (may already exist)"
fi

for locale in he en ar; do
  F="$TRANSLATIONS_DIR/$locale.json"
  if [ ! -f "$F" ]; then
    echo "Skip: $F not found"
    continue
  fi
  echo ">>> מעלה $locale.json..."
  curl -s -X POST "$SUPABASE_URL/storage/v1/object/$BUCKET/$locale.json" \
    -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
    -H "Content-Type: application/json" \
    --data-binary "@$F" >/dev/null
  echo "    OK: $locale.json"
done

echo ">>> מעדכן גרסאות ב-translation_versions..."
for locale in he en ar; do
  # Get current version
  CURRENT=$(curl -s -X GET "$SUPABASE_URL/rest/v1/translation_versions?locale=eq.$locale&select=version" \
    -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
    -H "Prefer: return=representation" | grep -o '"version":[0-9]*' | grep -o '[0-9]*')
  if [ -z "$CURRENT" ]; then
    echo "Warning: no row for locale=$locale in translation_versions (run migration 20260220000005_translations.sql first)"
    continue
  fi
  NEXT=$((CURRENT + 1))
  curl -s -X PATCH "$SUPABASE_URL/rest/v1/translation_versions?locale=eq.$locale" \
    -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" \
    -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
    -H "Content-Type: application/json" \
    -d "{\"version\":$NEXT,\"updated_at\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\"}" >/dev/null
  echo "    $locale: version $CURRENT -> $NEXT"
done

echo ""
echo "=== הסתיים. קבצי תרגום ב-Storage: $SUPABASE_URL/storage/v1/object/public/$BUCKET/{he,en,ar}.json"
