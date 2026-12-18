$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot

try {
    if (-not (Test-Path '.\supabase_config.json')) {
        throw 'Create supabase_config.json from supabase_config.example.json and enter the Supabase project URL and publishable/anon key.'
    }

    flutter run -d edge --dart-define-from-file=supabase_config.json
} finally {
    Pop-Location
}
