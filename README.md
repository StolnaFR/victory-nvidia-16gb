# victory-nvidia-16gb

Fork de [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) réglé pour un PC **RTX 4060 8 Go / 16 Go de RAM / Ryzen 5 5500** (6 cœurs, 12 threads).

> **Ce dépôt ne contient aucun fichier de jeu.** Il faut ton propre dump, obtenu légalement.
> Rien ici n'est affilié à l'éditeur du jeu ni à NVIDIA. Voir [docs/asset-policy.md](docs/asset-policy.md).

*English: this fork only adds a French one-click launcher and memory tuning for 16 GB PCs. The
upstream documentation (build, options, architecture) is kept in [README-upstream.md](README-upstream.md).*

## Pourquoi ce fork

L'upstream demande **32 Go de RAM ou plus**. Sur 16 Go, le jeu s'arrête au chargement ou le pilote
graphique plante en pleine partie, parce que Windows n'a plus de mémoire engagée pour les tampons
d'envoi de la carte. Ce fork ne change pas la couche elle-même : il ajoute un lanceur un-clic, des
profils adaptés à cette machine, des garde-fous mémoire, et il documente ce qui a été mesuré.

## Ce que ce fork ajoute

| Fichier | Rôle |
|---|---|
| `PLAY_FRAMEGEN.exe` | Lanceur un-clic **en exécutable** (353 Ko, aucune dépendance), menu en français : 6 modes, `lowres`, `fast`, `check`, `warm` |
| `scripts/play-gta6-framegen.ps1` | Détection CPU / RAM / VRAM / pilote, profils, tuning mémoire, contrôles avant lancement |
| `launcher/play-framegen-launcher.rs` | Source du lanceur `.exe`, compilé par `scripts/build-launcher.ps1` |
| `PLAY_FRAMEGEN.cmd` | Le même lanceur en script batch, gardé en secours |
| `SET-PAGEFILE.cmd` | Règle un fichier d'échange fixe de 48 Go (administrateur, une fois, puis redémarrage) |
| `README-upstream.md` | Documentation d'origine, conservée telle quelle |

`Play-VIctory.cmd` et le reste du code sont ceux de l'upstream.

### Réglages appliqués automatiquement (carte ≤ 9 Go de VRAM)

- `VICTORY_TEXTURE_ROOM_PERCENT=94` — la file de textures garde ses textures résidentes au lieu de
  les recharger en boucle (voir « Ce qui a été mesuré »). Le moteur ne garde que 78 % du budget tant
  que la frame generation tourne, et rend ces 22 % dès qu'elle est coupée ou abandonnée.
- `VICTORY_PIPELINE_WORKERS=2` — deux ouvriers de compilation de pipelines au lieu de deux tiers des
  threads : chacun garde des données en mémoire pendant le chargement.
- Pools de threads ramenés à 12 threads logiques : `VICTORY_THIN_THREADS=6`, `VICTORY_UNDER_THREADS=4`,
  `VICTORY_LAND_THREADS=3`, pour laisser des cœurs aux threads du jeu.
- Priorité `AboveNormal` au lieu de `High`.
- Avertissement et pause si moins de 1,5 Go de RAM libre, et si le fichier d'échange est trop petit.

## Matériel de référence

| | |
|---|---|
| CPU | Ryzen 5 5500, 6 cœurs / 12 threads |
| GPU | GeForce RTX 4060, 8 Go de VRAM |
| RAM | 16 Go |
| Fichier d'échange | 48 Go fixes sur SSD (`SET-PAGEFILE.cmd`) |

**Résultat attendu : 6 à 13 images par seconde** selon la scène, sur le profil Series S. La course
poursuite est la scène la plus lourde mesurée ici : ~11 000 draws par frame, 135 à 145 ms de
préparation CPU par frame, et la carte occupée seulement à 22–54 %. Autrement dit **le facteur
limitant est le CPU**, pas la carte : DLSS, frame generation ou une résolution plus basse ne
transforment pas ce chiffre. C'est cohérent avec l'exigence de 32 Go de l'upstream.

## Démarrage rapide

1. Prérequis : Windows 10/11 (x64), [Rust](https://rustup.rs) et les
   [Visual Studio Build Tools](https://visualstudio.microsoft.com/vs/community/) avec
   « Desktop development with C++ », une carte NVIDIA récente, et ton dump placé à côté de ce
   dossier (ou `game_dir.txt` avec son chemin).
2. **Une fois** : clic droit sur `SET-PAGEFILE.cmd` → *Exécuter en tant qu'administrateur*, puis
   redémarrer Windows.
3. `PLAY_FRAMEGEN.exe check` — doit afficher la carte, la VRAM, la RAM libre et `49152 Mo` de
   fichier d'échange.
4. `PLAY_FRAMEGEN.exe warm` — **recommandé, long** (plusieurs heures, une seule fois) : construit
   d'avance les shaders et les pipelines du jeu. Les deux plantages observés ici sont arrivés sur la
   création d'un pipeline en pleine partie ; en les construisant avant, ce moment disparaît.
5. `PLAY_FRAMEGEN.exe` puis **1** (premier démarrage, le plus sûr), ensuite **2** (ou **3** si tu
   veux plus d'images).

En jeu : **F1** ouvre les réglages, **F3** affiche les statistiques.

Le premier démarrage compile la couche (quelques minutes) et télécharge une fois les fichiers DLSS
de NVIDIA (~70 Mo).

## Release (lanceur `.exe`)

Le lanceur est livré en exécutable : **`PLAY_FRAMEGEN.exe`** (353 Ko, CRT statique, rien à installer).
Double-clic = le même menu que `PLAY_FRAMEGEN.cmd`, sans passer par un script batch. Les arguments
fonctionnent aussi : `PLAY_FRAMEGEN.exe check`, `PLAY_FRAMEGEN.exe warm`, `PLAY_FRAMEGEN.exe 2`.

- **Téléchargement :** l'asset `PLAY_FRAMEGEN.exe` de la dernière *release* du dépôt, ou
  `release/victory-nvidia-16gb-launcher-win64.zip` (exécutable + ce mode d'emploi).
- **Installation :** poser l'exécutable à la racine du dépôt, à côté du dossier `scripts\`.
- **Recompiler :** `scripts\build-launcher.ps1` (rustc, quelques secondes) ; source dans
  `launcher/play-framegen-launcher.rs`.

L'exécutable ne remplace pas la couche : il lui faut le dossier `scripts\` et
`target\release\victory.exe` (compilé au premier démarrage), donc un clone du dépôt et le dump du jeu.


## Les modes

| Mode | Profil | Frame generation | Plafond |
|---|---|---|---|
| 1 | Series S + DLSS Quality | non | 30 fps |
| 2 | Series S + DLSS Quality | 2x | 60 fps |
| 3 | Series S + DLSS Performance | 2x | 60 fps |
| 4 | Series S + DLSS Quality | non | aucun |
| 5 | Series X 2560x1440 + DLSS Performance | 2x | 60 fps (hors budget sur 8 Go) |
| 6 | Series X 2560x1440 + DLSS Quality | 2x | 60 fps (hors budget sur 8 Go) |

Les modes 5 et 6 demandent une confirmation explicite : ils dépassent la VRAM et la RAM de cette
machine.

## Ce qui a été mesuré (et pourquoi ces réglages)

- **Ligne de textures à 94 % — mais seulement sans frame generation.** À 90 % (défaut), la file restait au-dessus de sa ligne :
  6 793 Mo pour une ligne à 6 339 Mo, `no room, new textures wait` en boucle, 200 rechargements de
  texture et 82 ms de rafraîchissement par frame. À 94 %, les textures restent résidentes : moins de
  rechargements, donc moins de textures fausses et de CPU perdu.
- **Ne pas baisser le budget VRAM.** Un essai à `VICTORY_VRAM_BUDGET_MB=6400` avec une ligne à 74 %
  (4 736 Mo) a donné l'effet inverse : la scène demandait ~6 950 Mo, la file est restée 60 %
  au-dessus de sa ligne, et le jeu est tombé à 5 fps avec des textures et des lumières fausses.

- **94 % avec la frame generation, c'est ce qui cassait les textures (corrigé le 2026-11-28 au soir).**
  Le lanceur de ce fork imposait la ligne à 94 % dans tous les modes, y compris les modes 2, 3, 5 et 6
  qui ont la frame generation : il écrasait la réserve de 20 % que `scripts/play-foxhound.ps1` (et
  l'upstream) laisse à la frame generation pour ses tampons. Mesure du journal de 21:05–21:15 (mode 3,
  frame gen 2x, scène 960x540, sortie 1920x1080, ligne à 94 %) :

  | | |
  |---|---|
  | carte en service | **7 879 Mo pour un budget de 7 027 Mo** |
  | `no upload buffer` (`0x8007000E`) | **39 260** |
  | textures en attente | 31 848 |
  | slots « passed over unmapped » | 41 379 |
  | file de textures | ~6 000 Mo alloués, dont 1 200 Mo libres mais fragmentés |

  Autrement dit la carte était 850 Mo au-dessus de son budget : chaque tampon d'envoi refusé est une
  texture qui n'arrive pas, et chaque texture « passed over unmapped » est une surface qui perd la
  sienne. Le journal le dit aussi en clair : `no room, new textures wait` 516 fois sur la session.
  La correction est double : le lanceur passe 86 quand la frame generation est demandée (94 sinon), et
  le moteur, lui, ne laisse plus la ligne dépasser 86 % du budget quand `VICTORY_FRAMEGEN` (ou
  `VICTORY_FSR_FRAMEGEN`) est à 1 — quel que soit le lanceur, avec une ligne dans le journal au
  démarrage.

  **86 et non 80** (mesure du même soir à 22:37, même mode avec la ligne à 80 %) : plus un seul refus
  d'allocation (`no upload buffer` : **0** au lieu de 39 260) et la carte sous son budget (5 732 Mo
  pour 6 579), mais la file refusée en permanence (6 953 Mo pesés contre une ligne de 5 263 Mo),
  **25 655 textures en attente**, 1 871 Mo envoyés au lieu de 4 460, et le jeu a planté dans son
  propre code après une minute et demie (`écriture à l'adresse 0`, plus rien à charger pour les
  draws). 86 % est le milieu des deux mesures : la carte reste sous son budget et la file se remplit.

  Sur cette machine, la frame generation ne rend de toute façon presque rien : le facteur limitant
  est le CPU (2,8 à 7,6 fps dans ces deux sessions, et Streamline signale « Frame rate over 100 ms »
  à chaque image). Les modes 1 et 4, sans frame generation, rendent la réserve entière aux textures
  (ligne à 94 %) et sont la voie à essayer en premier si ça plante encore.
- **Fichier d'échange.** Aux plantages, Windows avait ~611 Mo de RAM libre et 96 % de mémoire
  engagée utilisée : les tampons d'envoi ne pouvaient plus être alloués (`0x8007000E`), puis le
  pilote fautait. C'est ce que règlent les 48 Go.

## Journaux

- Parties : `%LOCALAPPDATA%\victory\logs\` (le plus récent `victory-nvidia-<date>-<heure>.log`).
- Plantees du jeu : `%LOCALAPPDATA%\VIctory\data\7952987A\crashes.log` et les `*.crash.log`.
- Le lanceur affiche le chemin du journal au démarrage (ligne `Log: ...`).

## Plantages connus

Les deux premiers plantages observés sur cette machine étaient **dans le pilote NVIDIA**, pas dans le
jeu :

```
unhandled exception 0xc0000005 at nvwgf2umx.dll+0x332113 (read 0x36)
unhandled exception 0xc0000005 at nvwgf2umx.dll+0x1a3084 (read 0xc)
```

### 2026-11-28 23:03 — plus de plantage, mais les textures encore par défaut

La partie tient 7 minutes sans planter (la frame generation est abandonnée dès qu'elle ne peut pas
sulvre), mais les défauts visuels sont ceux d'avant : textures absentes, écrans noirs, clignotement.
Le journal dit pourquoi, en trois chiffres :

| | |
|---|---|
| carte | **7 721 Mo pour un budget de 6 983 Mo** — 738 Mo au-dessus |
| allocations refusées (`0x8007000E`) | **6 504** tampons d'envoi, **2 091 tampons *partagés***, 704 vues UAV, 61 relectures |
| file de textures | 4 069 Mo envoyées, **32 313 en attente**, 51 832 slots passés (mémoire démontée) |

Les tampons **partagés** sont le chemin de l'affichage : quand ils sont refusés, l'image manque, d'où
les écrans noirs et le clignotement — ce ne sont pas deux bugs mais un seul, la carte pleine.

**Essayé puis écarté (2026-11-28 23:20)** : `VICTORY_LEVELS_ON_DEMAND=1` sur une carte de 9 Go ou
moins. Une texture que le titre remplit ne prend alors sur la carte que les niveaux de mip
qu'il tient vraiment. Mesure de l'upstream (`docs/README-fxceless.md`) : **3,1 Go de la carte non
alloués** pour des niveaux que le titre ne tient pas, sans perte de périphérique ; le même document
chiffre 2,2 à 3,0 Go des copies en niveaux non tenus. Sur une carte qui n'a que ~4 Go pour les
textures, cela change tout : la file n'est plus refusée, donc les textures arrivent, et les tampons
partagés de l'affichage ne sont plus refusés. Le moteur a besoin du niveau 2 des ressources en tuiles
(la RTX 4060 l'a, `tier=4`). Les chiffres sont là : la carte est redescendue à **6 290 Mo (sous le
budget)** et les refus d'allocation sont passés de 6 504 à **zéro**. Mais le rendu est cassé : la
prison est ressortie **toute noire**, couleurs fausses — le titre échantillonne des niveaux que la
carte n'a pas reçus, et ceux-là se lisent comme des zéros (`crates/victory-gpu/src/tiles.rs`, « a
shader must not reach a level without memory (it reads zeros: a black texture) »). Les niveaux à la
demande sont donc **remis à 0** dans les deux lanceurs : mieux vaut des textures manquantes par
endroits que des surfaces noires partout.

### Ce qui remplace les niveaux à la demande : moins de tampons du titre sur la carte

Mesure du 23:03 : `the card's memory: 3739 copies 989 MB` — près de 1 Go de **copies de tampons du
titre** sur la carte, pour des tampons de 64 Ko et plus. Le lanceur demande maintenant
`VICTORY_CARD_BUFFERS_MIN_KB=1024` : seuls les tampons de 1 Mo et plus y sont copiés, le reste est lu
dans la mémoire du PC par le bus. C'est le deuxième réglage de l'option `fast`, mesuré par l'upstream
(420-450 ms de préparation ramenés à 240-350) : ~0,5 Go de VRAM rendus à la file de textures, et
aucune différence à l'image. `GTA6_NO_BUFFERS=1` garde les 64 Ko.

### 2026-11-28 23:27 — les trous dans les blocs de textures

Après le retrait des niveaux à la demande, la carte reste à **7 601 Mo pour un budget de 7 006** et le
journal dénombre encore 4 445 tampons d'envoi, 3 337 tampons partagés, 262 vues UAV et 127 relectures
refusés, plus **100 × `DLSS: the upscaling was not recorded: slEvaluateFeature: warning: out of VRAM
(39)`** — c'est le scintillement : quand DLSS ne peut pas enregistrer son upscale, l'image saute.
Mais la même ligne dit autre chose, et c'est le vrai gisement :

```
the texture queue's room: 7 601 MB in use - 1 312 MB free in texture blocks + ...
33 170 textures waiting
```

**1 312 Mo libres à l'intérieur des blocs de textures** pendant que 33 170 textures attendent. Cette
mémoire est déjà allouée sur la carte : la prendre ne coûte pas un octet de plus. La file la refusait
quand même, parce que son test de place (`resource::room`) compare une somme pondérée à sa ligne, sans
regarder si un trou assez grand existe. **Corrigé dans le moteur le 2026-11-28 (soir)** :
`pool::fits` dit si la texture tient dans un trou d'un bloc déjà tenu (32 Mo au plus, au-delà une
texture est une allocation à elle), et `draw.rs` l'essaie avant de retenir une texture faute de place.
Le journal compte ces envois (`a texture took a hole in a block already on the card, which grew
nothing`).

Deuxième correction du même soir, pour les **couleurs fausses** (les vêtements de la cinématique) :
les relectures d'une texture après son envoi étaient comptées en images (4, 12, 40, 120, 400, 900,
1 800), ce qui vaut trois minutes à 10 images par seconde mais **six à dix minutes à 5** — le temps
que garde une texture remplie tard ses premiers octets. `recheck_scale` multiplie ces intervalles par
la lenteur du titre, pour que la dernière relecture arrive au même moment réel quelle que soit la
cadence (`VICTORY_RECHECK_TIME=0` : les images, comme avant).

### 2026-11-29 00:02 — la frame generation est acceptée, puis coupée par notre propre garde

Avec la ligne à 78 %, le pilote **accepte** enfin la frame generation :

```
INFO victory_gpu::streamline: DLSS Frame Generation switched frame=2369 on=true times=2 code=0 result=
```

puis, soixante présents plus tard, elle est **retirée par notre garde** (celle du 22:50, qui abandonnait
la frame generation quand le titre ne tenait pas 10 images par seconde) :

```
WARN victory_gpu::streamline: frame generation given up for the run: the title presents slower than this...
INFO victory_gpu::streamline: DLSS Frame Generation switched frame=2429 on=false times=2 code=0 result="ok"
```

**Retirée** : elle contredisait exactement ce que ce fork veut. Reste la vraie limite, qui n'est pas un
réglage : DLSS Frame Generation ne peut rien générer quand une image dépasse 100 ms. Les sessions de ce
soir rendent 5,7 à 7,5 images par seconde (176 à 133 ms par image), le journal compte **571
`Frame rate over 100.00ms, reseting frame timer`**, et **`0 frames shown by it` dans les huit sessions
de la soirée** : la frame generation n'a jamais affiché une seule image sur cette machine. Pour qu'elle
en affiche, il faut passer sous 100 ms par image, soit ~10 images par seconde : `PLAY_FRAMEGEN.exe
fast` (`VICTORY_LATE_WAIT=3` + copies de tampons à partir de 1 Mo, mesurés par l'upstream à 420-450 ms
ramenés à 240-350) est le levier pour y arriver.

### 2026-11-28 23:55 — faire de la place à la frame generation

La frame generation n'a jamais tourné : `DLSS Frame Generation switched … code=39`, où 39 veut dire
« out of VRAM ». Deux corrections pour qu'elle ait sa place, au prix de textures moins résidentes :

1. **La ligne de textures suit la frame generation** : `VICTORY_TEXTURE_ROOM_PERCENT=78` quand elle
   est demandée (94 sinon). Les tampons de la frame generation (~1,5 Go avec les cibles et les
   allocations du titre) tiennent alors sur la carte *pendant* que les textures tiennent la leur. À
   86 % la carte était 339 Mo au-dessus de son budget et le pilote refusait.
2. **Le moteur fait la place lui-même quand le pilote refuse** (`resource::framegen_ask_room`) : au
   lieu d'abandonner la frame generation pour la partie, la passe de récupération
   (`resource::slot_evict`) laisse partir les textures que le titre ne dessine plus jusqu'à ce que la
   carte repasse sous `FRAMEGEN_UNDER_PERCENT` (74 % du budget, 1 Go par passe), puis la frame
   generation est redemandée 40 présents plus tard (`streamline`). Journal :
   `frame generation has no room for its buffers: idle textures are let go until the card is under
   this much of its budget, then it is asked again`.

Le prix est réel et à connaître : à 78 % la file garde environ 5,5 Go de textures au lieu de 6,5, donc
davantage de streaming et des textures qui peuvent manquer dans les lieux les plus denses. C'est le
choix « frame generation » ; les modes 1 et 4 font le choix inverse.

### 2026-11-28 23:42 — les trous marchent, la frame generation ne tient pas, il manque 339 Mo

Les textures vont bien mieux (« la prison, la cinématique avant la prison » : correctes) : le journal
compte **810 000 textures envoyées dans un trou** d'un bloc déjà tenu, et **13 531 Mo** de textures
envoyées depuis le début, contre 3 805 Mo avant. La partie tient plus longtemps, puis :

```
ERROR victory_gpu::host: a host state prelude did not record (0x8007000E)
```

D3D12 refuse un **allocateur de commandes** : la carte était à **7 350 Mo pour 7 011** — 339 Mo de
trop. Deux choses la remplissaient pour rien :

1. **`the card's memory: 83 copies 737 MB`** — 83 copies de tampons du titre, de 1 Mo et plus, qui
   prennent 737 Mo de la carte. Le lanceur plafonne maintenant `VICTORY_CARD_BUFFERS_MB=384` : ~350 Mo
   rendus à la file, pour 1 à 3 Mo par frame de trafic PCIe en plus (le journal donne ce chiffre).
2. **La frame generation demandait sa place et ne l'avait pas** : `DLSS Frame Generation switched …
   code=39 result=` — 39 est « out of VRAM ». Elle restait donc « on » sans jamais générer une image,
   en gardant 8 % du budget sous la ligne de la file pour rien (560 Mo). Le moteur l'abandonne
   maintenant pour la partie quand le pilote répond 39, et la ligne de la file revient à 94 %.

Autrement dit, sur cette carte, **mode 3 (frame generation 2x) ne peut pas fonctionner** avec cette
scène : il lui faudrait ~1 Go de tampons que la carte n'a pas. Les modes 1 et 4 la laissent de côté et
donnent ces 560 Mo aux textures.

### 2026-11-28 22:50 — le même offset revient, avec la frame generation

Après la correction de la ligne de textures (86 %), la partie a tenu 8 minutes et 8 369 images, à
3 à 8 fps, puis le même `nvwgf2umx.dll+0x332113 (read 0x36)`, **juste après l'une des rares créations
de pipeline en jeu**, avec 1,4 Go de RAM libre sur 16. La carte, elle, était sous son budget
(6 169 Mo pour 6 992) et aucune allocation n'a été refusée. Le journal dit aussi, image après image :

- `dlfgPresent.cpp:1323 [presentCommon] Frame rate over 100.00ms, reseting frame timer` — **571
  fois** : à cette cadence Streamline jette son minuteur et aucune image générée n'arrive à l'écran ;
- `commonInterface.h:256 [getTaggedResource] Failed to find global tag 'kBufferTypeDepth' /
  'kBufferTypeMotionVectors'` — 20 erreurs : des présents de frame generation sans les textures
  qu'elle exige.

`nvwgf2umx` est le pilote, et c'est là que vivent NGX et la frame generation DLSS. **Corrigé dans le
moteur le 2026-11-28 (soir)** : frame generation abandonnée pour la partie quand le titre ne tient pas
10 images par seconde (`give_up_framegen_if_slow` : `VICTORY_FRAMEGEN_SLOW_MS` = 100 ms sur
`VICTORY_FRAMEGEN_SLOW_PRESENTS` = 60 présents ; 0 pour ne jamais l'abandonner), avec un
avertissement dans le journal ; la ligne de la file de textures remonte alors d'elle-même de 86 à
94 % puisque la frame generation ne garde plus sa part. Le menu F1 la rallume quand on veut.

Ce qui reste à essayer si ce plantage revient au même offset, dans cet ordre :

1. `PLAY_FRAMEGEN.exe` → **W** (préconstruire les pipelines une fois, long) : le plantage arrive
   après une création de pipeline en jeu, et le prélude n'en fait plus aucune ;
2. modes **1** ou **4** (sans frame generation du tout, NGX hors du chemin) ;
3. réinstallation propre du pilote (DDU) et autre version, comme plus bas.

Les deux sont arrivés juste après la création d'un pipeline, avec la carte pleine et la RAM du PC
saturée. Mitigations, dans cet ordre : fichier d'échange de 48 Go, `warm` pour ne plus créer de
pipeline en jeu, applications fermées avant de jouer. Si ça se reproduit au même offset, c'est un
défaut de la version du pilote : réinstallation propre (DDU) et essai d'une autre version.

### 2026-11-28 15:36 — carte pleine (`0x8007000E`)

Une fois le fichier d'échange passé à 48 Go, la panne change de nature : plus de faute du pilote,
mais un refus d'allocation D3D12 en pleine course poursuite :

```
ERROR victory_gpu::host: a host state prelude did not record (... 0x8007000E)
ERROR victory_gpu::host: a host command list did not close (... 0x8007000E)
```

La mémoire vive ne manquait pas cette fois (41 Go de mémoire engagée disponible) : c'est la **VRAM**.
Au plantage, la file de textures occupait 6 101 Mo et les cibles de rendu 1 574 Mo, soit 6 827 Mo
sur un budget de 7 067 Mo — 240 Mo libres pour le pilote, qui n'a plus pu allouer ses allocateurs de
commandes. La scène demandait donc plus que les 8 Go de la carte.

Ce qui marche, dans cet ordre :

1. **F1 → SERIES S PICTURE → 1113X626** (ou 960X540). La carte n'était occupée qu'à 33 % et le
   facteur limitant est le CPU : baisser l'image ne coûte presque rien en images par seconde et
   libère environ 0,8 Go de cibles de rendu.
2. Si ça manque encore : `set VICTORY_TEXTURE_ROOM_PERCENT=90` dans la fenêtre du lanceur avant de
   démarrer (le lanceur respecte désormais la variable), ce qui laisse ~470 Mo de plus au pilote, au
   prix de rechargements de textures.
3. Ne pas revenir en 1920X1080, ne pas activer la frame generation (+1,5 à 2 Go), ne pas baisser le
   budget VRAM : à 74 % la file s'effondre (5 fps, textures fausses).

### 2026-11-28 15:46 — même cause, autre visage

Avec la scène en 1113x626, la panne revient sous sa première forme, la faute du pilote
(`0xc0000005 at nvwgf2umx.dll+0x332113`), au bout d'une minute et demie, précédée d'une erreur
Streamline (`presentCommon() was not observed`) et avec 6 742 Mo réellement occupés sur un budget de
6 908 Mo. C'est la même exhaustion de VRAM, vue par le pilote au lieu de D3D12.

Le levier est donc la taille de la scène, exposée en **option du lanceur** : le menu F1 n'est jamais
réécrit.

```
PLAY_FRAMEGEN.exe lowres     mode 2 avec la scene en 960x540, pour ce lancement
PLAY_FRAMEGEN.exe fast       lowres + les deux reglages CPU mesures (essai)
PLAY_FRAMEGEN.exe safe       lowres + lumiere a un seul rebond (maintenant le defaut)
PLAY_FRAMEGEN.exe            le mode choisi, avec le reglage du menu F1
```

`lowres` ne passe que `VICTORY_DLSS_MODE=performance` : l'image reste en 1920x1080, la scène descend à
960x540, ce qui rend environ 690 Mo de cibles de rendu. La carte n'étant occupée qu'à 33 % et le CPU
limitant, cela ne coûte presque rien en images par seconde.

### 2026-11-28 16:14 — encore au-dessus du budget (GPU retiré)

Plus loin dans la course (9 minutes) et avec la scène en 960x540, mais la carte était à 7 544 Mo pour
un budget de 6 908 Mo : cette fois ce n'est plus une faute `nvwgf2umx` mais un `device removed`
(« le GPU ne répondra à aucune autre commande »). Le lowres a donc aidé sans suffire. À combiner avec
la scène : `VICTORY_TEXTURE_ROOM_PERCENT=90` (ligne de la file plus basse) et
`VICTORY_CARD_BUFFERS_MB=768` (les copies de tampons du jeu restent en mémoire du PC, ~400 Mo de VRAM
rendus, un peu plus de trafic PCIe).

### 2026-11-28 19:15 — la carte se remplit, puis le GPU est retiré

Partie de 9 minutes en scène 960x540 (`performance`). Le journal montre deux choses, dans cet ordre :

- **les textures n'arrivent plus** : 85 576 envoyées (3 830 Mo), mais 33 478 en attente et 46 148
  « passed over unmapped » (leur mémoire n'était plus mappée au moment où le dessin la lisait). La
  file répond « no room, new textures wait » : 6 477 Mo pesés (6 326 Mo de ligne, 94 % d'un budget
  de 6 730 Mo). C'est ce qui donne les surfaces fausses ou absentes dehors.
- **puis D3D12 refuse tout** : `no upload buffer ... 0x8007000E` (4 Mo, puis 256 Ko), `no read-back
  buffer`, `no shared buffer`, et cinq secondes plus tard `device removed: 0x887A0005`.

Même mécanisme que le plantage de 15:36 : la file s'arrête à sa ligne, mais à 94 % il ne reste
**rien sous cette ligne** pour les allocations du titre (allocateurs de commandes, tampons d'envoi,
de relecture et partagés), qui ne demandent aucune place.

**Corrigé dans le moteur le 2026-11-28 (soir)** : `crate::resource::room` pèse 256 Mo de plus,
réservés à ces allocations (`VICTORY_CARD_ROOM_FOR_BUFFERS_MB` : 0 rend l'ancien comportement, 512
en garde davantage). La file s'arrête donc vers 91 % au lieu de 94 % : un peu moins de textures
gardées, mais de la place pour que le jeu alloue — c'est la différence entre des textures qui
manquent et un périphérique retiré. Le lanceur ne force plus `VICTORY_RIPE_BLOCKS=0` (blocs utilisés
dès leur création) : le moteur refait des blocs d'avance, comme l'upstream.

Si des textures manquent encore dehors, c'est la place et pas un bug : baisser la scène (F1) ou
fermer ce qui prend de la VRAM (navigateur, Discord) rend plus que de monter la ligne. Et si le
plantage ne revient pas, `VICTORY_CARD_ROOM_FOR_BUFFERS_MB=128` rend la moitié de la réserve.

### 2026-11-29 00:35 — la frame generation marche enfin, et le plafond est atteint

Session de 00:17 (mode 3, prison) : **la frame generation produit des images** —

```
DLSS Frame Generation: 8 presents with it on, 0 off, 8 frames shown by it
```

mais **8 images pour 8 présents** : Streamline génère au mieux une image par présent quand une frame
tient sous 100 ms, et ici elle en tient 145 (6,9 fps). La frame generation accompagnait donc les
présents sans en ajouter. Le reste de la frame : 108,9 ms de préparation sur le thread qui soumet,
45,5 ms de copie de retour pour 6,2 Mo, 13,2 ms de carte.

**Le plafond de cette machine est là, et il est documenté** : 30 images par seconde demandent 33 ms par
frame, il en faut 145, et le travail est la traduction de ~40 000 appels de liste par frame. Aucun
réglage du lanceur ne divise ce coût par quatre ; l'upstream lui-même annonce 6 à 13 fps sur ce titre.

### 2026-11-29 — mode 3 passe en turbo : les leviers qui restent

Journal du 00:58 (mode 3, 960x540, 5,9 fps, 169,5 ms par frame) :

| poste | mesure |
|---|---|
| thread qui soumet | **136,4 ms**, dont 35,6 ms de snapshots des plages que les shaders écrivent, 39,6 ms dans les étapes des listes, 25,1 ms à attendre les vols, 28,1 ms de copies (45,2 Mo) |
| copie de retour | 38,9 ms pour 8,8 Mo |
| carte | 37,5 ms — elle a du temps libre |
| listes traduites | 38 000 à 46 000 appels, **540 à 690 ms** tous threads confondus |

Le mode 3 demande maintenant :

- **8 threads de traduction** au lieu de 6 (`VICTORY_THIN_THREADS`), 5 de fond, 4 de dépose ;
- **768 Mo de copies de tampons sur la carte** au lieu de 384 (`VICTORY_CARD_BUFFERS_MB`) ;
- **8 ms par frame** pour la file de textures et **4 ouvriers de streaming** : c'est le combo complet
  qui a mesuré les chiffres ci-dessous, il est gardé tel quel.

**Mesuré le 2026-11-29 de 01:09 à 01:16** (mode 3, prison puis dehors) :

- **80 copies de 723 Mo** sont allées sur la carte et les snapshots du CPU sont tombés de **250 à
  28 Mo par frame** ; la prison est passée de 5,9 à **10-14,5 fps de base**, soit **20 à 29 images
  affichées** avec la frame generation 2x, toutes textures présentes ;
- dehors, la carte est montée à **6 849 Mo sur un budget de 7 001** (152 Mo libres) : D3D12 a refusé
  une allocation (`0x8007000E`, « host state prelude did not record ») et le pilote a planté
  (`nvwgf2umx+0x332113`).

**Le 512 Mo essayé ensuite est pire** : à 10:14 la carte a éjecté les copies (**0 Mo gardés**), le
CPU a repris **57 à 110 Mo de copies par frame**, le jeu est retombé à **4-5 fps** — et la carte est
montée quand même à **6 860 Mo sur 7 125**, jusqu'à la même faute du pilote (`0xc0000005` à
`nvwgf2umx+0x332113`, RAM système à 97 %, la frame generation toujours active). Le plafond de 768 Mo
est donc celui qui tient les copies en place ; c'est le garde-fou ci-dessous, pas la taille des
tampons, qui doit arrêter le crash.

Le moteur coupe la frame generation quand la carte garde **moins de 448 Mo libres pendant 3 s**
(`VICTORY_FRAMEGEN_ROOM_MB`, 0 à 1024), même sous son budget : la FG rend ses tampons aux textures
(~1,5 Go) au lieu de laisser la partie finir en `0x8007000E` ou en faute du pilote. Les deux crashes
avaient 152 et 265 Mo libres, sous les 192 Mo de l'ancien seuil qui n'a donc jamais pu se
déclencher. En prison (~1 Go libre) la FG reste ; dehors elle s'arrête, et F1 la redemande.

**Mesuré le 2026-11-29 10:27-10:34** (mode 3, prison puis braquage) : la FG a tenu la prison à
11-15 fps de base (22-30 affichés, 30-40 par moments), puis le garde-fou l'a coupée à 10:32:10 en
plein braquage — un à-coup de 3,2 s (p99) puis 2-10 fps sans FG. La carte a alors rempli ses textures
jusqu'à **7 738-7 829 Mo sur 7 095** et **18 804 refus de tampon d'upload** (`E_OUTOFMEMORY`) : c'est
ce qui donne les écrans noirs/blancs et l'image « différente » après le braquage. Aucune erreur de
texture n'a été relevée, les copies sur la carte restant à 768 Mo.

Quand la FG est abandonnée, la file de textures ne reprend donc plus ses 22 % d'un coup : elle est
plafonnée à **84 %** du budget au lieu des 94 % du lanceur, ce qui laisse ~700 Mo aux tampons d'upload
et aux cibles de rendu du titre. C'est ce plafond qui doit supprimer les écrans noirs/blancs. Pour
retrouver la FG après le braquage, revenir dans une zone légère (prison, intérieur) et appuyer sur F1.

**Mesuré le 2026-11-29 10:52-10:59** (dehors, braquages) : la FG a tenu 13-31 images (pointes 30-40),
puis le garde-fou l'a coupée à 10:57 ; deux minutes plus tard, ce n'est pas elle mais le **DLSS
upscaler** qui a manqué de VRAM (`out of VRAM (39)` trois fois, carte **7 627 Mo sur 7 061**, 0 refus
d'upload) et le pilote a planté (`0xc0000005` à `nvwgf2umx+0x332113`). Le moteur traite maintenant ce
refus comme celui des tampons de la FG : il fait de la place dans les textures (jusqu'à 74 % du
budget) et le DLSS réessaie à l'image suivante ; une upscaling réussie rend la place.

**Mesuré le 2026-11-29 11:11-11:19** : la FG a été coupée à 11:17:49 en plein braquage (règle des
448 Mo), puis la carte est montée à **6 987 Mo sur 7 050 (99 %)**, le DLSS a été refusé **7 fois**
(`out of VRAM (39)`) et le pilote a planté malgré la nouvelle éviction, trop tardive. Deux
changements : la FG **n'est plus abandonnée pour un simple manque de place** — le moteur lâche des
textures inactives (jusqu'à 74 % du budget) et la garde, parce que sans elle le jeu n'est pas
jouable ; et après un abandon, la ligne des textures reste à **78 %** au lieu de 84 %, pour laisser
la place à l'upscaler. Les textures peuvent donc manquer plus souvent (le motif arc-en-ciel), mais la
FG reste.

Avec ce garde-fou, compte sur les **20 à 29 images de la prison** et **pas de plantage mémoire** ;
dehors, la FG se coupera d'elle-même quand la carte sera pleine (jeu à 5-8 images de base, sans le
2x) plutôt que de planter. Pour afficher 30 images avec la FG 2x il faut 15 images de base, donc
66 ms par frame ; la couche en passe 100 à 136 sur ce CPU, et ce coût suit le nombre d'appels de
liste et la mémoire du titre, pas la résolution — descendre encore la scène n'y changerait rien.

Si le journal montre encore des snapshots (`shader writes looked for on the CPU`), ne pas baisser
`VICTORY_CARD_BUFFERS_MB` sous 768 : à 512 les copies sont éjectées et le jeu perd 5 fps. Essayer
`VICTORY_THIN_THREADS=10`, et `VICTORY_FRAMEGEN_ROOM_MB=512` pour couper la FG plus tôt si elle
tombe encore. Ne pas remonter la ligne de textures au-dessus de 78 % avec la frame generation : la
mesure du 23:42 a laissé la carte 339 Mo au-dessus de son budget et le pilote a refusé les tampons
de la FG.

### 2026-11-29 — la frame generation rend sa place quand elle ne tient pas

Le mode 3 (frame generation 2x) tenait 1,5 Go de la carte réservés à la frame generation même
quand celle-ci était refusée ou coupée : la file de textures s'arrêtait à 78 % du budget et le jeu
tournait à 6,9–7,3 fps au lieu de 8,7–10, sans qu'une seule image soit générée. Et la carte restait
au-dessus de son budget avec la frame generation sur elle (7 892 Mo pour 6 874 au journal du
00:02) : c'est ce qui termine une partie en `0x8007000E`.

Le moteur coupe maintenant la frame generation pour la partie, et rend ses 22 % aux textures, dès
que :

- une allocation est refusée (`0x8007000E`) alors qu'elle est allumée (`streamline::give_up_for_room`) ;
- la carte est restée plus de 3 secondes à plus de 256 Mo au-dessus de son budget avec elle
  (`VICTORY_FRAMEGEN_OVER_MB`, 0 à 2048). Journal : `frame generation is given up for the run ...`.

Elle est redemandée si on la rallume dans le menu F1. Le lanceur demande 94 % dans tous les modes ;
le moteur ne garde 78 % que tant que la frame generation tourne réellement, et les rend dès qu'elle
est coupée.

**Ce qui ne se règle pas** : DLSS Frame Generation ne peut pas inventer d'image quand une frame
dépasse 100 ms. À 6,9–7,3 fps (136–145 ms), elle accompagne les présents sans en ajouter
(`8 presents with it on, 8 frames shown`). Pour la voir doubler, il faut passer sous 100 ms par
image, ce qui n'est pas atteignable sur ce CPU avec cette scène : les modes 1 et 4 (sans frame
generation, 94 % de textures) restent les plus rapides et les plus stables.

`PLAY_FRAMEGEN.exe fast` n'est plus « LATE_WAIT + copies » (devenus le défaut) : il donne maintenant
**8 threads de traduction** au lieu de 6, 5 de fond, 3 de dépose, et 8 ms par frame pour les textures —
le seul essai qui reste sur ce CPU, à mesurer dans le journal (`list calls translated … ms`).

### 2026-11-29 13:12 — 1,8 Go réservés pour des cibles de rendu déjà faites

Partie de 9 minutes en cinématique (Series S 540p, frame generation coupée par le titre) : aucun
plantage, mais **16 575 textures en attente, 22 871 lectures d'une texture dont la mémoire n'était
plus là**, et la file qui répond **`no room, new textures wait` à chaque ligne** (96 fois). C'est ce
que le joueur voit : un visage sans sa texture, et des personnages dont la texture clignote.

La ligne de la file était pourtant sous le budget (78 % de 7 093 Mo) et **1 419 Mo étaient libres à
l'intérieur des blocs de textures**. Le coupable est la réserve pour les cibles de rendu
(`resource::targets_room_kept`) : elle ne rendait sa place qu'une fois les cibles à la moitié des
3 072 Mo réservés, seuil jamais atteint à 540p où elles plafonnent à ~1 200 Mo. **1 844 Mo restaient
donc réservés toute la partie** (7 270 Mo pesés contre une ligne de 5 530), et la passe de récupération
laissait partir les textures inactives depuis 1,5 s à chaque envoi : la file les refaisait, elles
disparaissaient, revenaient.

Corrigé : la réserve part dès que les cibles n'ont pas grandi de 64 Mo pendant 20 s (avant la première
croissance, elle reste, comme avant), et revient à la prochaine croissance. Rien n'est changé à la
ligne de 78 % ni à la frame generation.

### 2026-11-29 11:58 — la FG qui n'affiche rien garde 1,5 Go, et la pilote faute

Run de 11:52 à 11:59 en **960 × 540** (DLSS Performance, FG 2x). La correction de 11:32 a bien
fonctionné : l'upscaler n'a été refusé que **6 fois**, puis DLSS a été abandonné à 11:58:48
(`refused=6 over_mb=211`)… et le pilote a quand même fauté **17 secondes plus tard**, au même offset
(`0xc0000005` à `nvwgf2umx+0x332113`). Le journal dit pourquoi :

- la FG a été coupée à 11:58:42 par une allocation refusée (`0x8007000E`) — mais elle **gardait ses
tampons** (`DLSSG_RETAIN_RESOURCES_WHEN_OFF`), 1,5 Go sur une carte déjà à **7 457 Mo pour 7 039** ;
- coupée, elle a été **redemandée à chaque présent** : `97 × DLSS Frame Generation switched … code=39`
en 20 secondes (l'état « accepté » était le seul retenu, donc la demande refusée était refaite à
chaque image) ; le pilote a fauté 3 secondes après la dernière ;
- et elle n'affichait **rien du tout** : `4` à `8` présents avec elle, **0 image générée**, sur chaque
ligne pendant une minute (les frames font 155 à 390 ms, elle n'a pas le temps d'en insérer une).

Trois corrections, toutes dans `streamline.rs` :

1. **Une demande par changement** (`Calls::framegen_asked`) : ce qui a été demandé, accepté ou non,
n'est plus redemandé tant que `on`/`times` ne change pas ; et rien n'est demandé pendant l'attente
d'un nouvel essai. Après **5 refus** d'affilée, la FG est laissée telle quelle pour la partie — le
pilote n'est plus interrogé. F1 la redemande.
2. **Ses tampons sont rendus quand elle est coupée** : `DLSSG_RETAIN_RESOURCES_WHEN_OFF` n'est plus
demandé, donc les 1,5 Go reviennent aux textures et à l'upscaler. C'est ce qui manquait à l'upscaler
à 11:58.
3. **Une FG qui n'affiche aucune image est abandonnée** : si trois lignes de suite (trois secondes)
montrent des présents avec elle et **0 image générée**, elle abandonne sa part (`give_up_showing_nothing`),
au lieu de garder 1,5 Go pour rien. F1 la redemande.

Au total : plus de tempête d'appels au pilote, et la carte retrouve 1,5 Go là où les plantages
arrivent. En revanche **la FG n'accélère rien dehors** : à 155-390 ms par frame elle affiche 0 image
de plus (elle n'aide qu'en dessous de ~100-140 ms, c'est-à-dire en prison ou en intérieur). Dehors, le
chemin vers 20-30 images n'est donc pas la FG mais le coût CPU de la couche, mesuré ce run à
**88 à 148 ms de préparation par frame**, dont **42 à 110 ms de copies de tampons du titre
(72 à 104 Mo par frame)** et 5 à 9 ms de textures, plus 12 à 19 ms de copy-back.

### 2026-11-29 11:32 — l'upscaler refusé 122 fois, puis le pilote faute

Run de 11:24 à 11:32 en **1280 × 720 (DLSS Performance)** vers 1080p, frame generation 2x. La FG
n'a jamais été coupée (22 évictions d'urgence ont fait leur travail, aucune erreur de texture), mais à
partir de 11:31:27 l'upscaler a été refusé **122 fois** en 38 s (`slEvaluateFeature: warning: out of
VRAM (39)`) avec la carte à **7 033 à 7 077 Mo sur un budget de 7 039** et **423 à 736 Mo libres…
à l'intérieur des blocs de textures** : des trous que le pilote ne peut pas donner aux tampons de
NGX. À 11:32:08 le pilote a fauté (`0xc0000005` à `nvwgf2umx+0x332113`, `nvwgf2umx` →
`D3D12Core` → `victory.exe`).

La correction du 10:59 (faire de la place dans les textures et réessayer) n'était donc pas suffisante :
redemander au pilote ce qu'il vient de refuser ne libère rien, et c'est la répétition qui termine la
partie. Le moteur ne redemande plus à chaque image, il **escalade** (`streamline::upscaler_refused`) :

- 1er refus : éviction des textures inactives (jusqu'à 74 % du budget), puis **400 ms** sans
  redemander ; 800 ms après le deuxième, 1 500 ms ensuite. L'image garde ce qu'elle avait, comme
  pendant le refus, et la FG reçoit toujours les entrées de la frame ;
- 2e refus : la FG **rend sa part de la carte** (`give_up_for_room`) — c'est elle qui manque à
  l'upscaler, et sans upscaling frais elle ne montre que des images périmées ;
- 6e refus : **DLSS est abandonné pour la partie** (l'upscaler du jeu reprend, plus aucun appel au
  pilote), avec une erreur au journal qui dit quoi changer : `F1 > SERIES S PICTURE > 960X540`, ou
  `VICTORY_TEXTURE_ROOM_PERCENT` plus bas.

Au plus six appels au pilote au lieu de 122, et un message clair au lieu d'un `0xc0000005`. Une
upscaling réussie remet le compteur à zéro (`DLSS: the card has room for the upscaler's buffers
again`). À 720p avec la FG, les trois consommateurs (tampons DLSS, 1,5 Go de FG, 1,6 Go de cibles de
rendu) ne tiennent pas dans 8 Go : **540 (960 × 540, DLSS Performance)** reste le seul réglage où
DLSS, FG et textures tiennent ensemble.

### 2026-11-29 00:30 — le levier CPU mesuré passe en défaut

`VICTORY_LATE_WAIT=3` (les écritures des vols faites en bas de pipe) n'est plus l'option `fast` mais le
défaut sur une carte de 9 Go ou moins : c'est le seul levier mesuré sur la préparation d'une frame
(420-450 ms ramenés à 240-350 ms par l'upstream). Le journal de 00:02 dit où passe le temps sur cette
machine, à 7,3 fps (136,5 ms par frame) :

| | |
|---|---|
| thread qui soumet | **124 ms**, dont 38,8 ms de snapshots des plages que les shaders peuvent écrire, 45 à 52 ms dans les étapes des listes, 10,4 ms de copies |
| copies de retour | **58,6 ms** pour 12,3 Mo (le port PCIe) |
| carte | 3,2 ms — elle ne travaille presque pas |
| appels de liste traduits | 38 676 par frame, **540 ms** tous threads confondus |

Une frame de 30-40 images par seconde demanderait 25 à 33 ms ; il en faut 136. La frame generation
2x n'y changerait rien non plus : elle double l'affichage au mieux, et seulement à partir de 10 images
par seconde de base (aucune frame sous 100 ms). Le plafond réaliste de cette machine reste 6 à 13
images par seconde, comme le mesure l'upstream.

## Viser plus d'images par seconde

Mesure du 2026-11-28 16:05, course poursuite, scène en 960x540 : 4,8 à 8,6 fps, 117 à 207 ms par frame.
Le journal dit où passe le temps :

- **0,0 ms sur la carte** : le GPU n'est pas la limite.
- 61 à 80 ms de préparation sur le thread qui soumet, dont 33 à 48 ms de copies de tampons du titre
  (68 à 80 Mo par frame) et 2 à 3 ms de textures.
- 13 à 19 ms de copy-back.
- 80 460 appels de listes traduits par frame, **1 229 ms de temps CPU cumulé** (tous threads) : c'est
  la vraie limite. Réparti sur 12 threads, cela donne 117 à 207 ms par frame, donc 5 à 8 fps, et
  baisser la résolution n'y change rien : ce coût suit le nombre de draws (6 400 à 7 900 par frame).

D'où `PLAY_FRAMEGEN.exe fast` : `lowres` plus les deux réglages mesurés par l'upstream
(`VICTORY_LATE_WAIT=3`, `VICTORY_CARD_BUFFERS_MIN_KB=1024`), qui ramenaient 420-450 ms à 240-350 ms
sur sa machine. Compte sur ~1,3 à 1,5 fois mieux, pas sur 15 fps d'un coup. La seule façon d'afficher
15 à 20 images serait la frame generation 2x — 1,5 à 2 Go de VRAM, impossible sur 8 Go avec cette scène.

### Ce que `fast` a donné, et d'où viennent les défauts

Mesure du 2026-11-28 16:18 : **8,7 à 10 fps et aucun plantage** (carte à 6 036 Mo pour un budget de
6 908 Mo), mais beaucoup plus de défauts visuels. Trois causes distinctes, toutes visibles au journal :

- `a texture picked by index changed after its upload with nothing to tell of it` : des textures
  lues pendant que le titre les remplissait. `VICTORY_TEXTURE_NO_WAIT=0` a été essayé le même jour :
  161 avertissements au lieu de 200, mais 3,6 à 7,2 fps au lieu de 8,7 à 10 — abandonné.
  **Corrigé dans le moteur le 2026-11-28** : la mémoire d'une texture était relue cinq fois
  (4, 12, 40, 120 puis 400 images après son envoi, soit 576 au total), puis plus jamais — or la
  session de 16:53 en a trouvé **58 changées à cette cinquième et dernière relecture**, donc
  remplies plus tard encore et gardant pour toujours ce que leur mémoire contenait. Elles sont
  maintenant relues toutes les 1800 images (48 Kio par texture, ~1 Mo par image sur 40 000
  textures) : une texture remplie tard finit par arriver au lieu de garder ses mauvaises couleurs.
- Les intérieurs **blanchis** (capture du magasin) venaient de l'estimation de lumière de la couche :
  elle prend la lumière de la frame précédente, qu'elle avait elle-même relevée, et à 0.8 avec des
  murs qui renvoient 0.6 la lumière converge vers 1,9 fois un rebond — l'upstream parle des
  « overexposed rooms » (`crates/victory-gpu/src/ambient.rs`). **Corrigé dans le moteur le
  2026-11-28** : le rebond unique est désormais le défaut de tous les modes ;
  `VICTORY_AMBIENT_ONCE=0` rend l'ancien comportement (la lumière qui se renforce elle-même).
- Le sol et tout ce qui est à l'ombre sont **noirs** : la lumière indirecte et les ombres rayonnées
  du jeu ne sont pas encore implémentées par la couche (voir `docs/README-fxceless.md`, « Light in
  shadow »). Aucun réglage du lanceur n'y changera rien ; `VICTORY_BVH_BUILDER=1` (ray tracing) est
  marqué « slow, broken » et n'a pas à être activé.
- Un tirage est perdu quand la table de descripteurs d'une liste n'a plus de place
  (`no free dynamic descriptor slots`, une fois par partie) : un objet peut manquer.

Halo et lumières qui bavent (image de nuit) viennent aussi de l'estimation de lumière
(`VICTORY_AMBIENT=0.8`, `VICTORY_AMBIENT_AIR=1.5`) : la baisser assombrit la scène, l'enlever la rend
plus noire encore. À un seul rebond (le défaut), elle ne se renforce plus d'elle-même ; si un
intérieur reste trop lumineux, baisse `VICTORY_AMBIENT` (0.6, 0.5) plutôt que de couper l'estimation.

## Changer de pilote (DDU)

La faute `nvwgf2umx.dll+0x332113` revient à l'identique depuis le premier plantage : elle est dans le
pilote, pas dans le jeu. Pour l'écarter, il faut une **installation propre** d'une autre version.

1. Note la version actuelle : `PLAY_FRAMEGEN.exe check` affiche `(pilote 610.74)`. Garde le
   programme d'installation de cette version pour pouvoir y revenir.
2. Télécharge **DDU** (*Display Driver Uninstaller*, Wagnardsoft) et la version du pilote à essayer
   (une branche **Game Ready** plus ancienne, sur nvidia.fr/drivers). Enregistre les deux sur le
   disque, pas dans un dossier temporaire.
3. Débranche le réseau (câble ou Wi-Fi) : sinon Windows Update réinstalle un pilote au redémarrage,
   ce qui annule le test.
4. Redémarre en **mode sans échec** : Paramètres > Système > Récupération > Redémarrer maintenant >
   Dépannage > Options avancées > Paramètres de démarrage > Redémarrer > touche **4**.
5. Lance DDU : périphérique **GPU**, marque **NVIDIA**, puis **Clean and restart**.
6. Au retour sous Windows, installe le pilote téléchargé (installation personnalisée, décoche
   *GeForce Experience* si tu n'en veux pas), puis redémarre.
7. Rebranche le réseau et vérifie : `PLAY_FRAMEGEN.exe check` doit afficher la nouvelle version, et
   `HAGS` doit rester actif (Planification GPU accélérée par le matériel) pour la frame generation.
8. Rejoue la course poursuite avec `PLAY_FRAMEGEN.exe lowres`. Si le pilote faut au même offset,
   essaie une autre branche ; si le plantage disparaît, garde cette version.

Les fichiers DLSS viennent du dépôt (`nvidia-sdk/`), pas du pilote : rien à retélécharger.

## Licence et crédits

GPL-3.0 — voir [LICENSE](LICENSE). Ce dépôt est un fork de
[trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) (lui-même bâti sur
[Marvisak/VIctory](https://github.com/Marvisak/VIctory)), et conserve donc la même licence et les
mêmes auteurs. Les corrections de ce fork sont limitées au lanceur et à la documentation.

Pour proposer un correctif utile à tous, préférez une *pull request* vers l'upstream.
