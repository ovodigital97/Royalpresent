# PowerShell скрипт для подготовки файлов к деплою
# Использование: .\scripts\prepare-deploy.ps1

Write-Host "🚀 Подготовка файлов для деплоя на сервер..." -ForegroundColor Cyan
Write-Host ""

# Проверка, что мы в корне проекта
if (-not (Test-Path "docker-compose.yml")) {
    Write-Host "❌ Ошибка: запустите скрипт из корня проекта!" -ForegroundColor Red
    exit 1
}

# Папки и файлы, которые ИСКЛЮЧАЕМ
$excludePatterns = @(
    "node_modules",
    "Telegram-GorillaBot",
    ".git",
    "md",
    "тз.docx",
    "*.zip",
    "*.log"
)

Write-Host "📦 Исключаем из архива:" -ForegroundColor Yellow
$excludePatterns | ForEach-Object { Write-Host "  - $_" }
Write-Host ""

# Имя архива
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$archiveName = "nft_casino_deploy_$timestamp.zip"

Write-Host "📁 Создаём архив: $archiveName" -ForegroundColor Green

# Получаем все файлы, исключая ненужные
$filesToArchive = Get-ChildItem -Path . -Recurse -File | Where-Object {
    $file = $_
    $shouldExclude = $false
    
    foreach ($pattern in $excludePatterns) {
        if ($file.FullName -like "*$pattern*") {
            $shouldExclude = $true
            break
        }
    }
    
    -not $shouldExclude
}

# Создаём временную папку
$tempFolder = "temp_deploy_$timestamp"
New-Item -ItemType Directory -Path $tempFolder -Force | Out-Null

Write-Host "📋 Копируем файлы..." -ForegroundColor Yellow

# Копируем только нужные файлы
$filesToArchive | ForEach-Object {
    $relativePath = $_.FullName.Substring($PWD.Path.Length + 1)
    $destPath = Join-Path $tempFolder $relativePath
    $destDir = Split-Path $destPath -Parent
    
    if (-not (Test-Path $destDir)) {
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
    }
    
    Copy-Item $_.FullName -Destination $destPath
}

# Копируем важные папки целиком
$importantFolders = @("backend", "admin-panel", "tgapp", "nginx", "scripts")
Write-Host "📦 Копируем папки:" -ForegroundColor Yellow

foreach ($folder in $importantFolders) {
    if (Test-Path $folder) {
        Write-Host "  ✓ $folder" -ForegroundColor Green
        
        # Копируем все файлы из папки, кроме node_modules
        Get-ChildItem -Path $folder -Recurse -File | Where-Object {
            $_.FullName -notlike "*node_modules*"
        } | ForEach-Object {
            $relativePath = $_.FullName.Substring($PWD.Path.Length + 1)
            $destPath = Join-Path $tempFolder $relativePath
            $destDir = Split-Path $destPath -Parent
            
            if (-not (Test-Path $destDir)) {
                New-Item -ItemType Directory -Path $destDir -Force | Out-Null
            }
            
            Copy-Item $_.FullName -Destination $destPath -Force
        }
    }
}

# Копируем важные файлы
$importantFiles = @(
    "docker-compose.yml",
    "docker-compose.prod.yml",
    ".env",
    "env.example",
    "DEPLOY_GUIDE.md"
)

Write-Host ""
Write-Host "📄 Копируем файлы:" -ForegroundColor Yellow
foreach ($file in $importantFiles) {
    if (Test-Path $file) {
        Copy-Item $file -Destination (Join-Path $tempFolder $file) -Force
        Write-Host "  ✓ $file" -ForegroundColor Green
    } else {
        Write-Host "  ⚠ $file не найден" -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "🗜️ Создаём архив..." -ForegroundColor Yellow

# Создаём архив
Compress-Archive -Path (Join-Path $tempFolder "*") -DestinationPath $archiveName -Force

# Удаляем временную папку
Remove-Item -Path $tempFolder -Recurse -Force

Write-Host ""
Write-Host "✅ Готово!" -ForegroundColor Green
Write-Host ""
Write-Host "📦 Архив создан: $archiveName" -ForegroundColor Cyan
Write-Host "📊 Размер: $([math]::Round((Get-Item $archiveName).Length / 1MB, 2)) MB" -ForegroundColor Cyan
Write-Host ""
Write-Host "📤 Команда для переноса на сервер (замените YOUR_SERVER_IP!):" -ForegroundColor Yellow
Write-Host "scp $archiveName root@YOUR_SERVER_IP:/root/" -ForegroundColor White
Write-Host ""
Write-Host "🔧 На сервере выполните:" -ForegroundColor Yellow
Write-Host "cd /root" -ForegroundColor White
Write-Host "unzip $archiveName -d nft_casino" -ForegroundColor White
Write-Host "cd nft_casino" -ForegroundColor White
Write-Host "docker-compose up -d" -ForegroundColor White
Write-Host ""

