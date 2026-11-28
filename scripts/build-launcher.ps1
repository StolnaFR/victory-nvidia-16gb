# Construit PLAY_FRAMEGEN.exe a la racine du depot, a partir de launcher\play-framegen-launcher.rs.
# Pas de dependance : rustc seul (memes pre-requis que le reste du depot), CRT statique (aucun
# redistribuable a installer).
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$src = Join-Path $repo 'launcher\play-framegen-launcher.rs'
$out = Join-Path $repo 'PLAY_FRAMEGEN.exe'
if (-not (Get-Command rustc -ErrorAction SilentlyContinue)) {
    throw 'rustc introuvable : installe Rust (https://rustup.rs), puis relance.'
}
& rustc -O --edition 2021 -C target-feature=+crt-static -C strip=symbols $src -o $out
if ($LASTEXITCODE -ne 0) { throw "rustc a echoue (code $LASTEXITCODE)" }
Write-Host "OK: $out"
