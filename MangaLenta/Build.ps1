param([string]$Sdk=$env:ANDROID_HOME,[string]$Jdk=$env:JAVA_HOME,[string]$OutputDirectory=(Join-Path $PSScriptRoot 'build'),[string]$SigningKey)
$ErrorActionPreference='Stop'
if (!$Sdk -or !$Jdk) { throw 'Specify -Sdk and -Jdk (Android 35 SDK & JDK 17).' }
$env:JAVA_HOME=$Jdk
$env:Path="$Jdk\bin;$env:Path"
$bt=Join-Path $Sdk 'build-tools\35.0.0'
$platform=Join-Path $Sdk 'platforms\android-35\android.jar'
$classes=Join-Path $OutputDirectory 'classes'
$dex=Join-Path $OutputDirectory 'dex'
New-Item -ItemType Directory -Force $classes,$dex | Out-Null
function Run([string]$program,[string[]]$arguments){
    & $program @arguments
    if ($LASTEXITCODE -ne 0) {throw "Build failed: $program"}
}
Run "$Jdk\bin\javac.exe" @('-encoding','UTF-8','-source','8','-target','8','-classpath',$platform,'-d',$classes,"$PSScriptRoot\src\ru\lenta\reader\Reader.java")
Run "$Jdk\bin\jar.exe" @('cf',"$OutputDirectory\classes.jar",'-C',$classes,'.')
Run "$bt\d8.bat" @('--min-api','26','--lib',$platform,'--output',$dex,"$OutputDirectory\classes.jar")
Run "$bt\aapt2.exe" @('compile','--dir',"$PSScriptRoot\res",'-o',"$OutputDirectory\resources.zip")
Run "$bt\aapt2.exe" @('link','-o',"$OutputDirectory\base.apk",'-I',$platform,'--manifest',"$PSScriptRoot\AndroidManifest.xml",'-A',"$PSScriptRoot\assets","$OutputDirectory\resources.zip")
Run "$Jdk\bin\jar.exe" @('uf',"$OutputDirectory\base.apk",'-C',$dex,'classes.dex')
Run "$bt\zipalign.exe" @('-f','4',"$OutputDirectory\base.apk","$OutputDirectory\aligned.apk")
if(!$SigningKey -or !(Test-Path -LiteralPath $SigningKey)){throw 'Pass -SigningKey with the existing PKCS12 signing keystore. Keep it outside the repository.'}
$manifest=[xml](Get-Content -LiteralPath "$PSScriptRoot/AndroidManifest.xml" -Raw -Encoding utf8)
$version=$manifest.manifest.GetAttribute('versionName','http://schemas.android.com/apk/res/android')
Run "$bt\apksigner.bat" @('sign','--ks',$SigningKey,'--ks-pass','env:MANGALENTA_SIGNING_PASSWORD','--out',"$OutputDirectory\MangaLenta-$version.apk","$OutputDirectory\aligned.apk")
Run "$bt\apksigner.bat" @('verify','--verbose',"$OutputDirectory\MangaLenta-$version.apk")