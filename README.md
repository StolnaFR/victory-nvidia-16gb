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
  les recharger en boucle (voir « Ce qui a été mesuré »).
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

- **Ligne de textures à 94 %.** À 90 % (défaut), la file restait au-dessus de sa ligne :
  6 793 Mo pour une ligne à 6 339 Mo, `no room, new textures wait` en boucle, 200 rechargements de
  texture et 82 ms de rafraîchissement par frame. À 94 %, les textures restent résidentes : moins de
  rechargements, donc moins de textures fausses et de CPU perdu.
- **Ne pas baisser le budget VRAM.** Un essai à `VICTORY_VRAM_BUDGET_MB=6400` avec une ligne à 74 %
  (4 736 Mo) a donné l'effet inverse : la scène demandait ~6 950 Mo, la file est restée 60 %
  au-dessus de sa ligne, et le jeu est tombé à 5 fps avec des textures et des lumières fausses.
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
