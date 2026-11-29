# Lancier GTA VI sur trustno1-coder/VIctory-NVIDIA (base foxhound), adapte au PC de ce dossier :
# Ryzen 5 5500 (6 coeurs / 12 threads), GeForce RTX 4060 8 Go de VRAM, 16 Go de RAM.
# PLAY_FRAMEGEN.cmd lance ce fichier. Ce qu'il fait, dans l'ordre :
#   1. lit ce PC (coeurs logiques, RAM, carte, VRAM, pilote) et en deduit les pools de threads,
#      les ouvriers de pipelines et la place laissee aux textures sur la carte
#   2. verifie le fichier d'echange (indispensable avec 16 Go de RAM) et la planification GPU (HAGS)
#   3. trouve le dossier du jeu (game_dir.txt, le dossier voisin GTA6.Xbox.v1.0.2.1, puis une recherche)
#   4. sauvegarde les sauvegardes et verifie chaque fichier par SHA-256
#   5. telecharge les fichiers DLSS de NVIDIA une fois (about 70 MB)
#   6. lance scripts\play-foxhound.ps1, qui compile la couche au premier demarrage
# Modes :
#   1 PREMIER DEMARRAGE : Series S + DLSS Quality, sans frame generation, 30 fps (le plus sur)
#   2 RECOMMANDE        : Series S + DLSS Quality + frame generation 2x, 60 fps
#   3 PLUS RAPIDE       : Series S + DLSS Performance + frame generation 2x (plus flou), reglages turbo
#   4 SANS PLAFOND      : Series S + DLSS Quality, sans frame generation, sans cap
#   5 Series X 1440p DLSS Performance + 2x (au-dela de 8 Go de VRAM : avertissement)
#   6 Series X 1440p DLSS Quality + 2x (32 Go de RAM / 12 Go de VRAM : avertissement)
#   -Warm (PLAY_FRAMEGEN.cmd warm) : construit d'avance les shaders et pipelines du jeu, puis joue le mode 2.
param(
    [ValidateSet('1', '2', '3', '4', '5', '6')][string]$Mode = '1',
    [string]$GameDir = '',
    [switch]$Check,
    [switch]$NoBackup,
    [switch]$Warm,
    [switch]$LowRes,
    [switch]$Fast,
    [switch]$Safe,
    # Moins surexpose : lowres + un seul rebond + estimation de lumiere reduite (0.6).
    # Corrige les interieurs blanchis sans eteindre la lumiere de remplacement.
    [switch]$Dim
)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent

# --- 1. Ce PC -----------------------------------------------------------------------------------
$cpus = [Environment]::ProcessorCount
$ramGb = 0
try { $ramGb = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB, 1) } catch { }
$freeRamMb = 0
try { $freeRamMb = [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1KB) } catch { }
$gpuName = ''
$vramMb = 0
$driver = ''
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) {
    try {
        $line = (& nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader,nounits 2>$null | Select-Object -First 1)
        if ($line) {
            $p = $line -split ','
            if ($p.Count -ge 3) {
                $gpuName = $p[0].Trim()
                $v = 0
                if ([int]::TryParse($p[1].Trim(), [ref]$v)) { $vramMb = $v }
                $driver = $p[2].Trim()
            }
        }
    } catch { }
}
if (-not $gpuName) {
    $c = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'NVIDIA' } | Select-Object -First 1
    if ($c) { $gpuName = $c.Name }
}
$pageFile = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
$pageFileMb = 0
foreach ($p in $pageFile) { $pageFileMb += [int]$p.AllocatedBaseSize }
$hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode -ErrorAction SilentlyContinue).HwSchMode
$isWin11 = [Environment]::OSVersion.Version.Build -ge 22000
$hagsOff = ($hags -eq 1) -or ($null -eq $hags -and -not $isWin11)
$hagsText = if ($hags -eq 2) {
    'on'
} elseif ($null -eq $hags -and $isWin11) {
    'default (on in Windows 11)'
} else {
    'off: frame generation needs it (Settings > Display > Graphics)'
}
$smallRam = $ramGb -gt 0 -and $ramGb -lt 30
$smallVram = $vramMb -gt 0 -and $vramMb -le 9000

# --- 2. Les modes, et ce que ce PC peut en faire ---------------------------------------------------
$profiles = [ordered]@{
    '1' = [pscustomobject]@{ Label = 'PREMIER DEMARRAGE - Series S, DLSS Quality, sans frame generation, 30 fps'; SeriesS = $true;  Dlss = 'quality';     FrameGen = $false; Fps = 30;   Heavy = $false }
    '2' = [pscustomobject]@{ Label = 'RECOMMANDE - Series S, DLSS Quality, frame generation 2x, 60 fps';            SeriesS = $true;  Dlss = 'quality';     FrameGen = $true;  Fps = 60;   Heavy = $false }
    '3' = [pscustomobject]@{ Label = 'PLUS RAPIDE - Series S, DLSS Performance, frame generation 2x';                SeriesS = $true;  Dlss = 'performance'; FrameGen = $true;  Fps = 60;   Heavy = $false }
    '4' = [pscustomobject]@{ Label = 'SANS PLAFOND - Series S, DLSS Quality, sans frame generation';                 SeriesS = $true;  Dlss = 'quality';     FrameGen = $false; Fps = 1000; Heavy = $false }
    '5' = [pscustomobject]@{ Label = 'Series X 2560x1440, DLSS Performance, frame generation 2x';                    SeriesS = $false; Dlss = 'performance'; FrameGen = $true;  Fps = 60;   Heavy = $true }
    '6' = [pscustomobject]@{ Label = 'Series X 2560x1440, DLSS Quality, frame generation 2x';                        SeriesS = $false; Dlss = 'quality';     FrameGen = $true;  Fps = 60;   Heavy = $true }
}
$chosen = $profiles[$Mode]
$what = $chosen.Label

# A game folder holds the executable and its data (a lone copy of the exe does not count).
function Test-GameDir([string]$d) {
    if (-not $d -or -not (Test-Path (Join-Path $d 'game_scarlett_master.exe'))) { return $false }
    return (Test-Path (Join-Path $d 'shaders.rpf')) -or (Test-Path (Join-Path $d 'MicrosoftGame.config'))
}
function Find-GameDir {
    $txt = Join-Path $repo 'game_dir.txt'
    if (Test-Path $txt) {
        $d = (Get-Content $txt -Encoding UTF8 -TotalCount 1).Trim().Trim('"')
        if (Test-GameDir $d) { return $d }
    }
    # Le dump de ce dossier : GTA6.Xbox.v1.0.2.1 est pose a cote de VIctory-NVIDIA.
    $sibling = Join-Path $repo '..\GTA6.Xbox.v1.0.2.1'
    if (Test-GameDir $sibling) { return (Resolve-Path -LiteralPath $sibling).Path }
    foreach ($drive in (Get-PSDrive -PSProvider FileSystem | Where-Object { $null -ne $_.Free })) {
        $cands = @(Get-ChildItem $drive.Root -Directory -ErrorAction SilentlyContinue)
        $cands += @($cands | ForEach-Object { Get-ChildItem $_.FullName -Directory -ErrorAction SilentlyContinue })
        foreach ($c in $cands) { if (Test-GameDir $c.FullName) { return $c.FullName } }
    }
    return $null
}

if (-not $GameDir) { $GameDir = Find-GameDir }
$gameExe = if ($GameDir) { Join-Path $GameDir 'game_scarlett_master.exe' } else { '' }
$found = Test-GameDir $GameDir
$sl = Join-Path $repo 'nvidia-sdk\Streamline\bin\x64'
$victory = Join-Path $repo 'target\release\victory.exe'

# --- 3. Ce que le lanceur ferait, sans rien faire --------------------------------------------------
if ($Check) {
    Write-Host "repo:       $repo"
    Write-Host ("CPU:        {0} threads logiques" -f $cpus)
    Write-Host ("RAM:        {0} Go{1}" -f $ramGb, $(if ($smallRam) { ' (sous les 32 Go recommandes : fichier d''echange obligatoire)' } else { '' }))
    Write-Host ("RAM libre:  {0} Mo{1}" -f $freeRamMb, $(if ($freeRamMb -gt 0 -and $freeRamMb -lt 1500) { ' (tres bas : ferme des applications avant de jouer)' } else { '' }))
    Write-Host ("GPU:        {0}{1}" -f $(if ($gpuName) { $gpuName } else { 'pas de carte NVIDIA detectee' }), $(if ($driver) { " (pilote $driver)" } else { '' }))
    Write-Host ("VRAM:       {0}{1}" -f $(if ($vramMb) { "$vramMb Mo" } else { 'inconnue' }), $(if ($smallVram) { ' (8 Go : Series S conseille, Series X 1440p hors budget)' } else { '' }))
    Write-Host ("fichier d'echange: {0}" -f $(if ($pageFile.Count) { "$pageFileMb Mo" } else { 'AUCUN (le jeu s''arretera au chargement)' }))
    Write-Host "jeu:        $gameExe$(if (-not $found) { ' (INTROUVABLE)' })"
    Write-Host "mode:       $Mode - $what"
    Write-Host "DLSS:       $(if (Test-Path (Join-Path $sl 'sl.interposer.dll')) { 'present' } else { 'pas encore (telecharge au premier demarrage)' })"
    Write-Host "compile:    $(if (Test-Path $victory) { 'oui' } else { 'non (compile au premier demarrage)' })"
    Write-Host "HAGS:       $hagsText"
    if ($smallRam) {
        Write-Host 'Reglages 16 Go : 2 ouvriers de pipelines, Series S conseille, fichier d''echange sur le SSD.'
    }
    if ($smallVram) {
        Write-Host 'anti-crash: garde de RAM libre, fichier d''echange 48 Go, file de textures sous sa ligne'
        $room = if ($env:VICTORY_TEXTURE_ROOM_PERCENT) {
            "$($env:VICTORY_TEXTURE_ROOM_PERCENT) (VICTORY_TEXTURE_ROOM_PERCENT, environnement)"
        } else {
            '94 (le moteur garde 78 % tant que la frame generation tourne, et rend ces 22 % des qu''elle est coupee)'
        }
        Write-Host ("textures:   file a {0} % du budget de la carte" -f $room)
        $tiles = if ($env:VICTORY_LEVELS_ON_DEMAND -eq '1') {
            'NIVEAUX A LA DEMANDE ACTIVES : ~3 Go de gagne mais des textures noires (VICTORY_LEVELS_ON_DEMAND=1)'
        } else {
            'non (les textures gardent tous leurs niveaux : pas de texture noire)'
        }
        Write-Host ("niveaux:    {0}" -f $tiles)
        $buffers = if ($env:GTA6_NO_BUFFERS -eq '1') { '64 Ko (GTA6_NO_BUFFERS=1)' } elseif ($env:VICTORY_CARD_BUFFERS_MIN_KB) { "$($env:VICTORY_CARD_BUFFERS_MIN_KB) Ko (environnement)" } else { '1024 Ko : ~0,5 Go de VRAM rendu a la file de textures' }
        $cardTotal = if ($Mode -eq '3') { '768' } else { '384' }
        $cap = if ($env:GTA6_NO_BUFFERS -eq '1') { '' } elseif ($env:VICTORY_CARD_BUFFERS_MB) { ", total $($env:VICTORY_CARD_BUFFERS_MB) Mo (environnement)" } else { ", total $cardTotal Mo (mode 3 : 768 ; 512 essayes le 29/11 a 10:14 : copies evincees, 4-5 fps)" }
        Write-Host ("tampons:    copies sur la carte a partir de {0}{1}" -f $buffers, $cap)
        $pic = '720 (defaut du profil)'
        $savedFile = Join-Path $repo 'victory-settings.txt'
        if (Test-Path $savedFile) {
            $line = (@(Get-Content $savedFile | Where-Object { $_ -match '^VICTORY_MENU_S_RES=' }) | Select-Object -Last 1)
            if ($line) { $pic = ($line -split '=')[1] + ' (menu F1)' }
        }
        $why = if ($Fast) { 'fast' } elseif ($Safe) { 'safe' } elseif ($LowRes) { 'lowres' } else { '' }
        if ($Safe) { $pic = $pic + ' + lumiere a un seul rebond' }
        if ($why) { $pic = $pic + ' -> 540 pour ce lancement (option ' + $why + ', menu F1 inchange)' }
        Write-Host ("image:      {0}" -f $pic)
    }
    if ($smallRam -and $pageFileMb -lt 32768) {
        Write-Host ("fichier d'echange: {0} Mo (49152 Mo conseilles : SET-PAGEFILE.cmd, une fois, puis redemarrage)" -f $pageFileMb)
    }
    exit 0
}

if (-not $found) {
    Write-Host "Dossier du jeu introuvable. Ecris son chemin complet sur la premiere ligne de game_dir.txt dans"
    Write-Host "le dossier VIctory-NVIDIA (le dossier qui contient game_scarlett_master.exe)."
    exit 1
}

# Modes Series X : 1440p natif sur 8 Go de VRAM ne tient pas avec la frame generation.
if ($chosen.Heavy -and ($smallVram -or $smallRam)) {
    Write-Host 'ATTENTION : ce mode demande ~8 Go de VRAM pour la scene 2560x1440, plus 1,5 a 2 Go pour la'
    Write-Host 'frame generation, et depasse la RAM de ce PC. Sur une RTX 4060 8 Go / 16 Go de RAM il peut'
    Write-Host 's''arreter au chargement ou manquer de memoire pendant le jeu. Le mode 2 (Series S) est celui'
    Write-Host 'de ce PC.'
    $answer = Read-Host 'Continuer quand meme ? (o/N)'
    if ($answer -notmatch '^(o|O|y|Y)') { exit 1 }
}
if (Get-Process victory -ErrorAction SilentlyContinue) { Write-Host 'The game is already running. Close it first.'; exit 1 }

# --- 4. Sauvegardes : copie et verification fichier par fichier -----------------------------------
if (-not $NoBackup) {
    $src = Join-Path $env:LOCALAPPDATA 'victory\data\7952987A'
    if (Test-Path $src) {
        $root = if (Test-Path 'D:\') { 'D:\victory-save-backups' } else { Join-Path $env:USERPROFILE 'victory-save-backups' }
        $dst = Join-Path $root ('7952987A-{0:yyyyMMdd-HHmmss}-before-nvidia' -f (Get-Date))
        New-Item -ItemType Directory -Force $root | Out-Null
        Copy-Item $src $dst -Recurse -Force
        $files = @(Get-ChildItem $src -Recurse -File)
        $bad = 0
        foreach ($f in $files) {
            $t = Join-Path $dst $f.FullName.Substring($src.Length)
            try {
                if (-not (Test-Path $t) -or (Get-FileHash $f.FullName).Hash -ne (Get-FileHash $t).Hash) { $bad++ }
            } catch { $bad++ }
        }
        if ($bad) { Write-Host "Save backup check failed ($bad of $($files.Count) files). Not starting."; exit 1 }
        Write-Host "Saves backed up and checked: $dst ($($files.Count) files)"
    }
}

# --- 5. Fichier d'echange, DLSS de NVIDIA, planification GPU ---------------------------------------
# 16 Go de RAM : sans fichier d'echange actif, le chargement de la premiere scene epuise la memoire
# engagee de Windows (evenement 2004) et le jeu se ferme. Le fichier d'echange releve la limite.
if (-not $pageFile.Count) {
    Write-Host 'ATTENTION : aucun fichier d''echange actif, et ce PC a 16 Go de RAM. Sans lui le jeu'
    Write-Host 's''arretera au premier chargement de scene (memoire engagee de Windows epuisee).'
    Write-Host 'Active-le une fois : sysdm.cpl > Avance > Performances (Parametres) > Avance >'
    Write-Host 'Memoire virtuelle (Modifier) > coche "Gerer automatiquement", ou 16384 Mo sur le SSD,'
    Write-Host 'puis redemarre Windows. Le jeu demarre quand meme si tu continues.'
    $null = Read-Host 'Entree pour continuer, Ctrl+C pour arreter et le faire'
} elseif ($smallRam -and $pageFileMb -lt 32768) {
    Write-Host ("Fichier d'echange de {0} Mo : avec 16 Go de RAM et jusqu'a 22 Go de textures mappees, il en faut" -f $pageFileMb)
    Write-Host 'plus. Lance SET-PAGEFILE.cmd en administrateur (une fois, 48 Go sur le SSD), puis redemarre Windows.'
    Write-Host 'C''est la memoire engagee qui manque aux plantages du pilote (611 Mo de RAM libre, 96 pour cent).'
} elseif ($pageFileMb -lt 4096) {
    Write-Host ("Fichier d'echange de {0} Mo seulement : avec 16 Go de RAM, 8 Go ou plus evitent l'arret au chargement." -f $pageFileMb)
}
if ($smallRam -and $freeRamMb -gt 0 -and $freeRamMb -lt 1500) {
    Write-Host ("ATTENTION : {0} Mo de RAM libre seulement. Ferme Chrome, Discord, le navigateur, puis relance." -f $freeRamMb)
    Write-Host 'Sans memoire vive, Windows ne peut plus allouer les tampons d''envoi de la carte et le pilote plante.'
    $null = Read-Host 'Entree pour continuer quand meme, Ctrl+C pour arreter'
}
if (-not (Test-Path (Join-Path $sl 'sl.interposer.dll'))) {
    Write-Host 'Getting NVIDIA DLSS files (about 70 MB, once) ...'
    try { & (Join-Path $PSScriptRoot 'get-nvidia-sdks.ps1') }
    catch { Write-Host "Could not get them ($($_.Exception.Message)): the game runs without DLSS and frame generation." }
}
if ($hagsOff) { Write-Host 'Hardware-accelerated GPU scheduling is off: frame generation will not work until it is on.' }

# --- 6. Demarrage ----------------------------------------------------------------------------------
if (-not (Test-Path $victory)) { Write-Host 'First start: building the layer, a few minutes ...' }
Write-Host "Starting GTA VI: $what"
Write-Host 'In the game: F1 settings menu, F3 stats panel. Keep this window open while playing.'
$env:VICTORY_GAME_DIR = $GameDir
$ErrorActionPreference = 'Continue'
# Pools de threads pour CE CPU : 12 threads logiques (Ryzen 5 5500). Les valeurs mesurees sur 16 et
# 24+ threads sont ramenees a 12 pour laisser des coeurs aux threads du jeu lui-meme ; GTA6_NO_TUNE=1
# laisse les valeurs de foxhound.
$more = @{ VICTORY_PLACED_ORDER = '1' }
if ($cpus -ge 24) { $more.VICTORY_THIN_THREADS = '12'; $more.VICTORY_UNDER_THREADS = '8'; $more.VICTORY_LAND_THREADS = '8' }
elseif ($cpus -ge 16) { $more.VICTORY_THIN_THREADS = '12'; $more.VICTORY_UNDER_THREADS = '8'; $more.VICTORY_LAND_THREADS = '6' }
elseif ($cpus -ge 12) { $more.VICTORY_THIN_THREADS = '6'; $more.VICTORY_UNDER_THREADS = '4'; $more.VICTORY_LAND_THREADS = '3' }
elseif ($cpus -ge 8) { $more.VICTORY_THIN_THREADS = '4'; $more.VICTORY_UNDER_THREADS = '3'; $more.VICTORY_LAND_THREADS = '2' }
else { $more.VICTORY_THIN_THREADS = '2'; $more.VICTORY_UNDER_THREADS = '2'; $more.VICTORY_LAND_THREADS = '1' }
# MODE 3, reglages turbo (2026-11-29, mesures des 01:09-01:16). Le journal du 00:58 (5,9 fps,
# 169,5 ms par frame) disait ou passe le temps : 136 ms sur le thread qui soumet, dont 35,6 ms a
# copier 250 Mo de plages pour chercher ce que les shaders y ont ecrit, et 39,6 ms dans les etapes
# des listes ; 540 ms de traduction tous threads confondus. Les leviers mesures :
#  - la comparaison des tampons du titre se fait sur la carte au lieu du CPU (`shadow::card_room_for`).
#    A 768 Mo, 80 copies de 723 Mo sont allees sur la carte et les snapshots CPU sont tombes de 250 a
#    28 Mo par frame : la prison est passee de 5,9 a 10-14,5 fps de base (20 a 29 avec la frame
#    generation), toutes textures presentes.
#    L'essai a 512 Mo (10:14) est pire : la carte a ejecte les copies (0 Mo gardes), le CPU a repris
#    57 a 110 Mo de copies par frame et le jeu est retombe a 4-5 fps, sans meme baisser la carte
#    (6 860 Mo). 768 Mo sont le plafond qui tient les copies en place.
#  - 8 threads de traduction au lieu de 6 (le mode `fast` avait deja ce chiffre) : 540 ms ramenes a
#    ~400 ms muraux. Le combo complet (768 Mo, 8 ms de passage des textures, 4 ouvriers, 8 threads)
#    est celui qui a mesure 10-14,5 fps : on le garde tel quel.
# Dehors la carte est montee a 6 849/7 001 (01:16) et 6 860/7 125 (10:14) : c'est la frame generation
# qui ne tient pas. Le moteur la coupe des que la carte garde moins de 448 Mo libres pendant 3 s
# (`VICTORY_FRAMEGEN_ROOM_MB`) et rend ses ~1,5 Go aux textures, au lieu de finir en 0x8007000E ou en
# faute du pilote (0xc0000005). En prison (~1 Go libre) elle reste.
if ($Mode -eq '3') {
    $more.VICTORY_THIN_THREADS = '8'
    $more.VICTORY_UNDER_THREADS = '5'
    $more.VICTORY_LAND_THREADS = '4'
    $more.VICTORY_TEXTURE_STAGE_MS = '8'
    $more.VICTORY_DSTORAGE_WORKERS = '4'
}
# 16 Go de RAM : deux ouvriers de compilation de pipelines au lieu de deux tiers des threads (chacun
# garde des donnees en memoire pendant le chargement) ; c'est ce qui a permis de depasser le point de
# plantage sur la machine de 32 Go (docs\windows-memory.md), a plus forte raison ici.
if ($smallRam) { $more.VICTORY_PIPELINE_WORKERS = '2' }
# 8 Go de VRAM : NE PAS baisser la ligne de la file de textures. Essai du 2026-11-28 14:35 avec un
# budget de 6400 Mo et une ligne a 74 pour cent (4736 Mo) : la course demande ~6950 Mo de textures, la
# file est restee 60 pour cent au-dessus de sa ligne (102 "no room, new textures wait"), les textures
# ont ete retenues et rechargees en boucle (5 fps, textures et lumieres fausses). Les valeurs de foxhound
# (80 pour cent avec frame generation, 86 sans) laissent la file respirer : c'est ce qui donnait 13 fps.
# La ligne par defaut (90 pour cent) laisse encore la file au-dessus d'elle (6793 Mo pour 6339 Mo le
# 2026-11-28 14:50 : "no room" en boucle, textures rechargees 200 fois, 82 ms de rafraichissement par
# frame). 94 pour cent rend aux textures ce que les copies de tampons leur prennent : moins de
# rechargements, donc moins de textures fausses et de CPU perdu.
# Mais 94 pour cent laisse peu au pilote : le 2026-11-28 15:36, en pleine course poursuite, la file
# occupait 6827 Mo d'un budget de 7067 (6101 Mo de textures + 1574 Mo de cibles de rendu) et D3D12 a
# refuse d'allouer un allocateur de commandes (0x8007000E : "host state prelude did not record").
# Une valeur explicite dans l'environnement est respectee, pour essayer 90 ou 92 sans toucher a ce
# fichier (90 / 88 laissent 470 a 750 Mo au pilote, au prix de rechargements de textures).
#
# Depuis le 2026-11-28 19:15, le moteur garde EN PLUS 256 Mo sous cette ligne pour les allocations du
# titre lui-meme (allocateurs de commandes, tampons d'envoi, de relecture et partages), qui ne
# demandent aucune place : a 94 % sans cette reserve, D3D12 a refuse des tampons de 4 Mo et de 32 Ko,
# puis le peripherique a ete retire (0x887A0005). 94 % vaut donc maintenant ~91 % pour les textures.
# VICTORY_CARD_ROOM_FOR_BUFFERS_MB=0 enleve la reserve (ancien comportement), =512 l'augmente.
# La frame generation (Streamline) prend 1,5 a 2 Go de la carte pour ses tampons (vecteurs de flux,
# image precedente, file de presents). C'est le MOTEUR qui s'en charge : tant qu'elle est demandee,
# `resource::held_for_framegen` tient la ligne de la file a 78 % du budget (mesure du 2026-11-28
# 23:42 : a 86 % la carte etait 339 Mo au-dessus et le pilote refusait ses tampons), et des qu'elle
# est coupee -- refus du pilote, allocation refusee, ou carte restee au-dessus de son budget
# (`streamline::give_up_for_room`) -- la ligne revient a 94 % et les textures reprennent ses 22 %.
# Le lanceur demande donc 94 dans tous les cas. Mesures des 21:05 et 22:37 : a 94 % sans cette garde
# la carte etait 850 Mo au-dessus (39 260 refus d'allocation, textures manquantes) ; a 80 % la file
# etait refusee toute la partie (25 655 textures en attente). 78 % laisse la frame generation
# s'installer sans affamer la file, et elle ne garde cette part que tant qu'elle tourne.
if ($smallVram -and -not $env:VICTORY_TEXTURE_ROOM_PERCENT) {
    $more.VICTORY_TEXTURE_ROOM_PERCENT = '94'
}
$textureLine = if ($env:VICTORY_TEXTURE_ROOM_PERCENT) { "$($env:VICTORY_TEXTURE_ROOM_PERCENT) (environnement)" } else { '94 (le moteur garde 78 % tant que la frame generation tourne, et rend ces 22 % des qu''elle est coupee)' }
# NE PAS ACTIVER LES NIVEAUX A LA DEMANDE ICI. `VICTORY_LEVELS_ON_DEMAND=1` (une texture ne prend
# que les niveaux de mip que le titre tient) marche sur le papier : essai du 2026-11-28 23:20, la carte
# est passee de 7 721 Mo (738 au-dessus du budget) a 6 290 Mo (sous le budget) et les refus
# d'allocation de 6 504 a ZERO. Mais le rendu est casse : la prison est ressortie TOUTE NOIRE et les
# couleurs fausses, parce que le titre echantillonne des niveaux que la carte n'a pas (ils se lisent a
# zeros : une texture noire, c'est ecrit dans crates/victory-gpu/src/tiles.rs). Le laisser a 0.
if ($smallVram -and -not $env:VICTORY_LEVELS_ON_DEMAND) { $more.VICTORY_LEVELS_ON_DEMAND = '0' }
# A la place, on reprend la VRAM des copies de tampons du titre sur la carte : 64 Ko en copiait
# 3 739 (989 Mo mesure le 2026-11-28 23:03). A 1 Mo, seuls les gros y vont (~0,5 Go de gagne, et moins
# de comparaisons par frame : c'est le deuxieme reglage de l'option `fast`, mesure par l'upstream a
# 420-450 ms de preparation contre 240-350). Ce qui reste en memoire du PC est lu par le bus : un peu
# plus de trafic PCIe, aucune difference a l'image. GTA6_NO_BUFFERS=1 garde les 64 Ko.
if ($smallVram -and -not $env:GTA6_NO_BUFFERS -and $env:VICTORY_CARD_BUFFERS_MIN_KB -ne '1024') {
    $more.VICTORY_CARD_BUFFERS_MIN_KB = '1024'
}
# Et le total de ces copies sur la carte : 83 copies de 1 Mo et plus faisaient encore 737 Mo le
# 2026-11-28 23:42 (mesure : `the card's memory: 83 copies 737 MB`). A 384 Mo la file de textures
# reprend ~350 Mo, pour 1 a 3 Mo par frame de trafic PCIe en plus -- et c'est ce qui manquait pour que
# la carte tienne : a 23:42 elle etait 339 Mo au-dessus de son budget et D3D12 a refuse un allocateur de
# commandes (`a host state prelude did not record`, 0x8007000E), ce qui termine la partie.
if ($smallVram -and -not $env:GTA6_NO_BUFFERS -and -not $env:VICTORY_CARD_BUFFERS_MB) {
    # Mode 3 : 768 Mo (mesure des 01:16 : snapshots CPU 250 -> 28 Mo par frame, prison 10-14,5 fps
    # de base). A 512 Mo (10:14) les copies sont evincees et le jeu retombe a 4-5 fps. Les autres
    # modes gardent 384 Mo.
    $more.VICTORY_CARD_BUFFERS_MB = if ($Mode -eq '3') { '768' } else { '384' }
}
# LEVIER CPU MESURE, desormais le defaut et non plus l'option `fast` : VICTORY_LATE_WAIT=3 fait les
# ecritures des vols en bas de pipe. Mesure de l'upstream (docs/README-fxceless.md) : la preparation
# d'une frame passe de 420-450 ms a 240-350 ms. Ici, journal du 2026-11-29 00:02 a 7,3 fps : 124 ms sur
# le thread qui soumet, dont 38,8 ms de snapshots des plages que les shaders peuvent ecrire et 58,6 ms
# de copie de retour ; c'est ce que LATE_WAIT=3 attaque. GTA6_NO_TUNE=1 ou VICTORY_LATE_WAIT dans
# l'environnement gardent la main.
if ($smallVram -and -not $env:VICTORY_LATE_WAIT) { $more.VICTORY_LATE_WAIT = '3' }
if ($env:GTA6_NO_TUNE -eq '1') { $more = @{}; Write-Host 'GTA6_NO_TUNE=1: foxhound defaults (no pool or placed-order tuning).' }
else { Write-Host ("Tuning for {0} logical CPUs, {1} GB RAM, {2} MB VRAM: {3}" -f $cpus, $ramGb, $vramMb, (($more.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ' ')) }
# Option lowres (PLAY_FRAMEGEN.exe lowres) : la scene en 960x540 pour ce lancement seulement. La taille
# de la scene vient de VICTORY_DLSS_MODE (l'image reste en 1920x1080), donc le menu F1 n'est jamais
# modifie. Mesure du 2026-11-28 15:46 : en 1280x720 la carte etait pleine (6742 Mo pour un budget de
# 6908, 1556 Mo de cibles de rendu) et le pilote a faut a nvwgf2umx+0x332113 ; en 960x540 les cibles
# de rendu prennent ~690 Mo de moins, pour presque aucune image perdue (carte occupee a 33 %, CPU
# limitant).
if ($LowRes -or $Fast -or $Safe) {
    $more.VICTORY_DLSS_MODE = 'performance'
    Write-Host 'Option lowres : scene 960x540 (DLSS Performance) pour ce lancement ; le menu F1 reste tel quel.'
}
# Option safe (PLAY_FRAMEGEN.exe safe) : lowres, et l'estimation de lumiere de la couche en UN SEUL
# rebond, ce qui est desormais le defaut du moteur pour tous les modes (crates/victory-gpu/src/
# ambient.rs, VICTORY_AMBIENT_ONCE=0 rend l'ancien comportement). L'ancienne estimation prenait la
# lumiere de la frame precedente, qu'elle avait elle-meme relevee : a 0.8 avec des murs qui renvoient
# 0.6, elle convergeait vers 1.9 fois un rebond, "more near pale surfaces and lamps (the overexposed
# rooms)" — c'est ce qui blanchissait les interieurs sur les captures du 2026-11-28. L'option reste
# pour forcer le reglage si VICTORY_AMBIENT_ONCE=0 traine dans l'environnement.
if ($Safe) {
    $more.VICTORY_AMBIENT_ONCE = '1'
    Write-Host 'Option safe : estimation de lumiere a un seul rebond (le defaut du moteur depuis le 2026-11-28).'
}
# Option dim : la meme chose, plus l'estimation de lumiere elle-meme abaissement (0.8 -> 0.6). Sans
# elle, le parametre -Dim ne faisait rien du tout.
if ($Dim) {
    $more.VICTORY_AMBIENT_ONCE = '1'
    $more.VICTORY_AMBIENT = '0.6'
    $more.VICTORY_AMBIENT_AIR = '1.0'
    Write-Host 'Option dim : un seul rebond et lumiere d''ambiance a 0.6 (interieurs moins blancs).'
}
# Option fast (PLAY_FRAMEGEN.exe fast) : lowres + les deux reglages CPU documentes (docs/README-fxceless.md,
# 420-450 ms ramenes a 240-350 ms sur la machine de l'upstream). LATE_WAIT=3 laisse les ecritures des
# vols se faire en bas de pipe ; CARD_BUFFERS_MIN_KB=1024 ne copie sur la carte que les tampons de 1 Mo
# et plus (moins de comparaisons par frame, plus de lectures par le bus). A mesurer : le journal donne le
# detail frame par frame.
if ($Fast) {
    # Les deux reglages ci-dessus sont maintenant le defaut (LATE_WAIT=3 et copies a partir de 1 Mo), donc
    # `fast` fait autre chose : il donne plus de threads a la traduction des listes. Mesure du
    # 2026-11-29 00:17 : 38 676 a 40 000 appels de liste traduits par frame coutent 540 ms tous threads
    # confondus (~90 ms muraux avec 6 threads) et le thread qui soumet passe 105 a 113 ms par frame
    # au demeurant. 8 threads de traduction au lieu de 6 peuvent ramener ces 90 ms a ~70, au prix de
    # coeurs pris au jeu lui-meme : a mesurer, c'est un essai.
    $more.VICTORY_THIN_THREADS = '8'
    $more.VICTORY_UNDER_THREADS = '5'
    $more.VICTORY_LAND_THREADS = '3'
    # Et moins de temps passe sur les textures par frame (16 ms par defaut) : des frames plus regulieres,
    # des textures qui arrivent un peu plus lentement.
    $more.VICTORY_TEXTURE_STAGE_MS = '8'
    Write-Host 'Option fast : 8 threads de traduction (au lieu de 6), 5 de fond, 3 de depose, textures 8 ms/frame.'
}
# Ce que la session demande explicitement passe par -More. play-foxhound efface les VICTORY_* de la
# session avant d'appliquer ses reglages : sans ce passage, `set VICTORY_CARD_BUFFERS_MB=1024` (ou
# 512, ou VICTORY_THIN_THREADS=10) serait perdu et le moteur reprendrait son defaut. Les chemins et
# les VICTORY_MENU_* restent dehors (foxhound les garde, et le menu est ecrit par le lanceur).
$kept = 'VICTORY_CONFIG', 'VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR', 'VICTORY_HOME',
    'VICTORY_STREAMLINE_DIR', 'VICTORY_FIDELITYFX_DIR'
foreach ($e in @(Get-ChildItem Env:VICTORY_* -ErrorAction SilentlyContinue)) {
    if ($e.Name -like 'VICTORY_MENU_*' -or $e.Name -in $kept) { continue }
    $more[$e.Name] = $e.Value
}
$opts = @{ SeriesS = $chosen.SeriesS; Dlss = $chosen.Dlss; FrameGen = $chosen.FrameGen; Fps = $chosen.Fps }
$opts.More = $more
# -Warm : `victory preload` construit d'avance les pipelines du jeu (le plantage est arrive sur un
# "first bind" en pleine partie, et chaque nouveau pipeline coute 300 a 650 ms). Long, garde entre
# les demarrages.
if ($Warm) {
    $opts.Preload = $true
    Write-Host 'PRELOAD: les shaders et pipelines du jeu sont construits avant de jouer (cela peut prendre des heures, une seule fois).'
}
# RTX 50 cards do multi frame generation: 4x there (the layer asks the driver and gives no more than it does).
# GTA6_FRAMEGEN_X=2..6 overrides. RTX 40 stays at 2x.
if ($opts.FrameGen) {
    if ($env:GTA6_FRAMEGEN_X -match '^[2-6]$') { $opts.FrameGenX = [int]$env:GTA6_FRAMEGEN_X }
    elseif ($gpuName -match 'RTX\s*50\d\d') { $opts.FrameGenX = 4 }
    $fgx = if ($opts.FrameGenX) { $opts.FrameGenX } else { 2 }
    Write-Host ('GPU: {0}; frame generation {1}x' -f $gpuName, $fgx)
    if ($smallVram) {
        Write-Host ('Textures: ligne de la file a {0} pour cent du budget.' -f $textureLine)
        Write-Host 'Si des textures manquent encore dehors : F1 -> SERIES S PICTURE -> 960X540.'
        Write-Host 'Ce que cette machine peut rendre : le CPU traduit ~40 000 appels de liste par frame et'
        Write-Host 'passe 124 ms par frame sur le seul thread qui soumet. Les mesures du fork donnent 6 a 13 fps.'
        Write-Host 'La frame generation double l''affichage SI une frame tient sous 100 ms (10 fps de base).'
    }
}
# 6 coeurs : le thread qui soumet les commandes est la limite ; AboveNormal suffit a lui donner la main
# sans affamer Windows, contrairement a High sur une machine de jeu.
if ($cpus -lt 16) {
    $null = Start-Job -ArgumentList $repo -ScriptBlock {
        param($r)
        $end = (Get-Date).AddMinutes(15)
        while ((Get-Date) -lt $end) {
            $p = Get-Process victory -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$r*" }
            if ($p) { $p | ForEach-Object { $_.PriorityClass = 'AboveNormal' }; break }
            Start-Sleep -Seconds 2
        }
    }
    Write-Host "Priorite AboveNormal pour le jeu au demarrage ($cpus threads logiques)."
}
& (Join-Path $PSScriptRoot 'play-foxhound.ps1') -Exe $gameExe -Build release @opts
