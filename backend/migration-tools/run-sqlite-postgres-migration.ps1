param(
    [Parameter(Mandatory = $true)]
    [string]$SqlitePath,
    [Parameter(Mandatory = $true)]
    [string]$UploadDirectory
)

$ErrorActionPreference = 'Stop'
$backend = Split-Path -Parent $PSScriptRoot
$sqliteFullPath = (Resolve-Path -LiteralPath $SqlitePath).Path
$uploadFullPath = (Resolve-Path -LiteralPath $UploadDirectory).Path
$repository = Join-Path $env:USERPROFILE '.m2\repository'
$tempBuild = Join-Path ([IO.Path]::GetTempPath()) ('smartbite-migration-' + [guid]::NewGuid().ToString('N'))
$secureBuffers = @()

try {
    $env:SMARTBITE_SQLITE_PATH = $sqliteFullPath
    $env:SMARTBITE_UPLOAD_DIR = $uploadFullPath
    $env:SPRING_DATASOURCE_URL = Read-Host 'Paste the Supabase JDBC URL from Project Settings > Database > Connect'
    $env:SPRING_DATASOURCE_USERNAME = Read-Host 'Enter the Supabase database username'
    $databasePassword = Read-Host 'Enter the Supabase database password' -AsSecureString
    $databaseBstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($databasePassword)
    $secureBuffers += $databaseBstr
    $env:SPRING_DATASOURCE_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($databaseBstr)
    $env:SUPABASE_URL = Read-Host 'Enter the Supabase project URL'
    $env:SUPABASE_STORAGE_BUCKET = Read-Host 'Storage bucket name (press Enter for catalog)'
    if ([string]::IsNullOrWhiteSpace($env:SUPABASE_STORAGE_BUCKET)) {
        $env:SUPABASE_STORAGE_BUCKET = 'catalog'
    }
    $storageSecret = Read-Host 'Enter the Supabase service role key' -AsSecureString
    $storageBstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($storageSecret)
    $secureBuffers += $storageBstr
    $env:SUPABASE_SERVICE_ROLE_KEY = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($storageBstr)

    if ($env:SUPABASE_URL.TrimEnd('/') -ne 'https://trwbyeddbpwyyjadroqg.supabase.co') {
        throw 'Expected the SmartBite Supabase URL.'
    }
    $headers = @{apikey=$env:SUPABASE_SERVICE_ROLE_KEY; Authorization="Bearer $env:SUPABASE_SERVICE_ROLE_KEY"}
    $endpoint = $env:SUPABASE_URL.TrimEnd('/') + '/storage/v1/bucket'
    $buckets = Invoke-RestMethod -Method Get -Uri $endpoint -Headers $headers
    $existing = $buckets | Where-Object { $_.id -eq $env:SUPABASE_STORAGE_BUCKET }
    if (!$existing) {
        $body = @{id=$env:SUPABASE_STORAGE_BUCKET;name=$env:SUPABASE_STORAGE_BUCKET;public=$true;file_size_limit=5242880;allowed_mime_types=@('image/png','image/jpeg','image/webp')} | ConvertTo-Json
        Invoke-RestMethod -Method Post -Uri $endpoint -Headers $headers -ContentType 'application/json' -Body $body | Out-Null
    } elseif (!$existing.public) {
        throw 'Existing bucket is private. Use a separate public catalogue bucket.'
    }
    & (Join-Path $backend 'mvnw.cmd') -f (Join-Path $backend "pom.xml") -q -Psqlite-migration dependency:resolve
    if ($LASTEXITCODE -ne 0) {
        throw 'Maven could not resolve the migration drivers.'
    }

    $sqliteJar = Get-ChildItem (Join-Path $repository 'org\xerial\sqlite-jdbc') -Filter 'sqlite-jdbc-*.jar' -Recurse | Sort-Object FullName | Select-Object -Last 1
    $postgresJar = Get-ChildItem (Join-Path $repository 'org\postgresql\postgresql') -Filter 'postgresql-*.jar' -Recurse | Sort-Object FullName | Select-Object -Last 1
    if ($null -eq $sqliteJar -or $null -eq $postgresJar) {
        throw 'The SQLite and PostgreSQL migration drivers were not found in the Maven cache.'
    }

    New-Item -ItemType Directory -Path $tempBuild | Out-Null
    & javac --release 21 -d $tempBuild (Join-Path $PSScriptRoot 'SqliteToPostgresMigration.java')
    if ($LASTEXITCODE -ne 0) {
        throw 'The migration utility did not compile.'
    }

    $classPath = @($tempBuild, $sqliteJar.FullName, $postgresJar.FullName) -join ';'
    & java -cp $classPath com.smartbite.migration.SqliteToPostgresMigration
    if ($LASTEXITCODE -ne 0) {
        throw 'The migration did not complete. Check the setup and retry after reviewing the target database.'
    }
}
finally {
    foreach ($name in @('SMARTBITE_SQLITE_PATH', 'SMARTBITE_UPLOAD_DIR', 'SPRING_DATASOURCE_URL', 'SPRING_DATASOURCE_USERNAME', 'SPRING_DATASOURCE_PASSWORD', 'SUPABASE_URL', 'SUPABASE_STORAGE_BUCKET', 'SUPABASE_SERVICE_ROLE_KEY')) {
        Remove-Item -Path "Env:$name" -ErrorAction SilentlyContinue
    }
    foreach ($buffer in $secureBuffers) {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($buffer)
    }
    if (Test-Path -LiteralPath $tempBuild) {
        Remove-Item -LiteralPath $tempBuild -Recurse -Force
    }
}
