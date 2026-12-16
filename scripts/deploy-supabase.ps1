[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectRef
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

if ([string]::IsNullOrWhiteSpace($env:SUPABASE_ACCESS_TOKEN)) {
    throw 'Set SUPABASE_ACCESS_TOKEN to a scoped Supabase personal access token.'
}

npx --yes supabase link --project-ref $ProjectRef
npx --yes supabase db push --linked --yes
npx --yes supabase functions deploy admin-otp --project-ref $ProjectRef
npx --yes supabase functions deploy admin-create-user --project-ref $ProjectRef

$otpSecrets = @()
foreach ($name in @('SEMAPHORE_API_KEY', 'RESEND_API_KEY', 'OTP_EMAIL_FROM')) {
    $value = [Environment]::GetEnvironmentVariable($name)
    if (-not [string]::IsNullOrWhiteSpace($value)) {
        $otpSecrets += "$name=$value"
    }
}
if ($otpSecrets.Count -gt 0) {
    npx --yes supabase secrets set @otpSecrets --project-ref $ProjectRef
} else {
    Write-Warning 'No OTP delivery secrets were found; live SMS/email OTP remains unconfigured.'
}

Write-Output 'Database and Edge Functions deployed.'
Write-Output 'Set SEMAPHORE_API_KEY, RESEND_API_KEY, and OTP_EMAIL_FROM through Supabase secrets before live OTP testing.'
