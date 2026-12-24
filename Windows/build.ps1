# Requires Windows, .NET SDK 8 and optionally Inno Setup 6 for installer creation.
param([switch] $Installer, [switch] $UseExistingPublish)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$project = Join-Path $PSScriptRoot 'StarlitChristmasTree.csproj'
$dist = Join-Path $root 'dist/windows'
$publish = Join-Path $PSScriptRoot 'publish'
New-Item -ItemType Directory -Force $dist | Out-Null
if (!(Test-Path (Join-Path $root 'Resources/gallery.html'))) { throw 'Shared gallery.html is missing' }
if (!$UseExistingPublish) {
    dotnet publish $project --configuration Release --runtime win-x64 --self-contained true --output $publish
    if ($LASTEXITCODE -ne 0) { throw 'Windows publish failed' }
    # Retain independent license notices for the self-contained .NET and WebView2 SDK packages.
    $nuget = (dotnet nuget locals global-packages --list) -replace '^global-packages:\s*',''
    foreach ($package in @('microsoft.netcore.app.runtime.win-x64','microsoft.netcore.app.host.win-x64','microsoft.windowsdesktop.app.runtime.win-x64','microsoft.web.webview2')) {
        $packageFolder = Join-Path $nuget $package
        if (!(Test-Path $packageFolder)) { continue }
        foreach ($version in Get-ChildItem $packageFolder -Directory) {
            $notices = Get-ChildItem $version.FullName -File | Where-Object {$_.Name -match '(?i)license|notice|eula'}
            if ($notices) {
                $noticeDir = Join-Path (Join-Path (Join-Path $publish 'ThirdParty') $package) $version.Name
                New-Item -ItemType Directory -Path $noticeDir -Force | Out-Null
                $notices | Copy-Item -Destination $noticeDir -Force
            }
        }
    }
}
foreach ($file in @('StarlitChristmasTree.exe','Resources/gallery.html','Resources/index.html','LICENSE.md','THIRD-PARTY-NOTICES.md')) {
    if (!(Test-Path (Join-Path $publish $file))) { throw "Missing publish resource: $file" }
}
Copy-Item (Join-Path $PSScriptRoot 'README.md') (Join-Path $publish 'WINDOWS-README.md') -Force
$portable = Join-Path $dist 'StarlitChristmasTree-Windows-x64-portable-preview-unsigned.zip'
if (!$UseExistingPublish -or !(Test-Path $portable)) { Compress-Archive -Path (Join-Path $publish '*') -DestinationPath $portable -Force }
if ($Installer) {
    $compiler = Get-Command ISCC.exe -ErrorAction SilentlyContinue
    $iscc = if ($compiler) { $compiler.Source } else { "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" }
    if (!(Test-Path $iscc)) { throw 'Inno Setup 6 not found. The portable zip is available.' }
    # This is Microsoft's redistributable Evergreen bootstrapper. Verify its Authenticode signature before bundling.
    $bootstrapper = Join-Path $env:TEMP 'MicrosoftEdgeWebview2Setup.exe'
    Invoke-WebRequest 'https://go.microsoft.com/fwlink/p/?LinkId=2124703' -OutFile $bootstrapper
    $auth = Get-AuthenticodeSignature -FilePath $bootstrapper
    if ($auth.Status -ne 'Valid' -or $auth.SignerCertificate.Subject -notmatch 'Microsoft Corporation') { throw 'Unable to verify the Microsoft WebView2 bootstrapper' }
    & $iscc "/DPublishDir=$publish" "/DBootstrapperFile=$bootstrapper" (Join-Path $PSScriptRoot 'setup.iss')
    if ($LASTEXITCODE -ne 0) { throw 'Installer build failed (portable zip remains available)' }
}
Get-ChildItem $dist | Select-Object Name,Length
