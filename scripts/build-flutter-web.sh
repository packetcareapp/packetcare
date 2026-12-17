#!/usr/bin/env sh
set -eu

SUPABASE_URL="${SUPABASE_URL:-https://gxidjdfcmftjkjkgghqg.supabase.co}"
SUPABASE_ANON_KEY="${SUPABASE_ANON_KEY:-sb_publishable_7pzaRanHLQW-aulWykN_Eg_dTVWjxab}"

if ! command -v flutter >/dev/null 2>&1; then
  if [ ! -x /tmp/flutter-sdk/bin/flutter ]; then
    git clone --depth 1 --branch stable https://github.com/flutter/flutter.git /tmp/flutter-sdk
  fi
  export PATH="/tmp/flutter-sdk/bin:$PATH"
fi

flutter --version
flutter build web --release \
  --dart-define="SUPABASE_URL=${SUPABASE_URL}" \
  --dart-define="SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY}"
