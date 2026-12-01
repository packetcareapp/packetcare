[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SupabaseUrl,

    [Parameter(Mandatory = $true)]
    [string]$SupabaseAnonKey
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if ($SupabaseUrl -match '^YOUR_|^\s*$') {
    throw 'SUPABASE_URL must be replaced with the real Supabase project URL.'
}
if ($SupabaseAnonKey -match '^YOUR_|^\s*$') {
    throw 'SUPABASE_ANON_KEY must be replaced with the real publishable key.'
}

npm ci
npm test
npm run build
flutter test
flutter analyze --no-pub
flutter build apk --release --no-pub `
    --dart-define="SUPABASE_URL=$SupabaseUrl" `
    --dart-define="SUPABASE_ANON_KEY=$SupabaseAnonKey"
