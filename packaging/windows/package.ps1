# Builds dist\Canto-Setup-x86_64.exe from a finished `cargo build --release`. Needs Qt (QT_ROOT_DIR) and Inno Setup.
param([string]$Version = (Select-String -Path Cargo.toml -Pattern '^version = "(.+)"').Matches[0].Groups[1].Value)
$ErrorActionPreference = "Stop"
$app = "dist\canto"; $setup = "dist\setup"
Remove-Item dist -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $app, $setup | Out-Null
function Run($program) { & $program @args; if ($LASTEXITCODE) { throw "$program ended with $LASTEXITCODE" } }

Copy-Item target\release\canto.exe, LICENSE $app
Run "$env:QT_ROOT_DIR\bin\windeployqt.exe" --release --no-translations --no-compiler-runtime --no-opengl-sw `
    --qmldir crates\canto-app\qml "$app\canto.exe"
# The C++ library next to the program, so nothing has to be installed for the whole computer
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -property installationPath
$crt = Get-ChildItem "$vs\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT" | Sort-Object FullName | Select-Object -Last 1
Copy-Item "$crt\*.dll" $app

# Microsoft's own small installer, for the rare computer without WebView2
$webview = "$setup\MicrosoftEdgeWebview2Setup.exe"
Invoke-WebRequest "https://go.microsoft.com/fwlink/p/?LinkId=2124703" -OutFile $webview
$signed = Get-AuthenticodeSignature $webview
if ($signed.Status -ne "Valid" -or $signed.SignerCertificate.Subject -notlike "*O=Microsoft Corporation*") { throw "WebView2 setup is not from Microsoft" }

Copy-Item packaging\windows\setup\*.png $setup
Run "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" /Qp "/DVersion=$Version" "/DSource=$((Resolve-Path $app).Path)" packaging\windows\canto.iss
Get-Item dist\Canto-Setup-x86_64.exe | ForEach-Object { "$($_.Name) $([math]::Round($_.Length / 1MB)) MB" }
