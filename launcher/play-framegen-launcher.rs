//! Lanceur Windows (double-clic) pour ce fork : remplace PLAY_FRAMEGEN.cmd.
//!
//! Meme menu, memes modes, meme script PowerShell (`scripts\play-gta6-framegen.ps1`).
//! Aucune dependance : `scripts\build-launcher.ps1` le compile avec rustc en un seul .exe.
//! Usage : PLAY_FRAMEGEN.exe [1..6 | check | warm]

use std::env;
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};

const TITLE: &str = "GTA VI - VIctory-NVIDIA (RTX 4060 8 Go / 16 Go de RAM)";

const MENU: &str = "\
================================================
  GTA VI - VIctory-NVIDIA, DLSS + frame generation
  Ryzen 5 5500 / RTX 4060 8 Go / 16 Go de RAM
================================================
  1. PREMIER DEMARRAGE : Series S + DLSS Quality, 30 fps, sans frame gen
  2. RECOMMANDE        : Series S + DLSS Quality + frame gen 2x, 60 fps
  3. PLUS RAPIDE       : Series S + DLSS Performance + frame gen 2x
  4. SANS PLAFOND      : Series S + DLSS Quality, sans frame gen
  5. Series X 1440p DLSS Performance + 2x  (trop lourd: 8 Go de VRAM)
  6. Series X 1440p DLSS Quality + 2x      (trop lourd: 32 Go conseilles)
  L. RECOMMANDE SI CA PLANTE : mode 2, scene 960x540 (menu F1 inchange)
  F. PLUS RAPIDE (essai) : lowres + reglages CPU mesures
  S. FIDELE : lowres, textures qui attendent la memoire stable
  C. Verifier ce PC et ce qui est pret (ne lance rien)
  W. Preconstruire les shaders et pipelines (une fois, long), puis mode 2
  Q. Quitter

  Lance d'abord le 1 pour verifier que le jeu charge, puis le 2.
  La course poursuite remplit les 8 Go de VRAM : L baisse la scene (960x540)
  pour ce lancement, sans toucher au reglage du menu F1.
  Anti-crash : fichier d'echange 48 Go (SET-PAGEFILE.cmd en administrateur)
  et 1,5 Go de RAM libre avant de jouer.
";

#[link(name = "kernel32")]
extern "system" {
    fn SetConsoleTitleW(name: *const u16) -> i32;
}

fn set_title(text: &str) {
    let mut wide: Vec<u16> = text.encode_utf16().collect();
    wide.push(0);
    // SAFETY: le tampon est termine par un zero et reste vivant pendant l'appel.
    unsafe { SetConsoleTitleW(wide.as_ptr()) };
}

fn pause() {
    print!("\nAppuie sur Entree pour fermer...");
    let _ = io::stdout().flush();
    let mut line = String::new();
    let _ = io::stdin().read_line(&mut line);
}

fn on_path(exe: &str) -> Option<PathBuf> {
    let path = env::var_os("PATH")?;
    env::split_paths(&path)
        .map(|dir| dir.join(exe))
        .find(|p| p.is_file())
}

fn powershell() -> PathBuf {
    // PowerShell 7 s'il est installe, sinon celui de Windows.
    on_path("pwsh.exe").unwrap_or_else(|| PathBuf::from("powershell.exe"))
}

fn launcher_dir() -> PathBuf {
    env::current_exe()
        .ok()
        .and_then(|exe| exe.parent().map(Path::to_path_buf))
        .unwrap_or_else(|| PathBuf::from("."))
}

/// Les arguments passes au script pour un choix du menu.
fn script_args(pick: &str) -> Option<Vec<String>> {
    match pick {
        "1" | "2" | "3" | "4" | "5" | "6" => Some(vec!["-Mode".into(), pick.into()]),
        "CHECK" => Some(vec!["-Check".into()]),
        "WARM" => Some(vec!["-Mode".into(), "2".into(), "-Warm".into()]),
        "L" | "LOWRES" => Some(vec!["-Mode".into(), "2".into(), "-LowRes".into()]),
        "F" | "FAST" => Some(vec!["-Mode".into(), "2".into(), "-LowRes".into(), "-Fast".into()]),
        "S" | "SAFE" => Some(vec!["-Mode".into(), "2".into(), "-LowRes".into(), "-Safe".into()]),
        _ => None,
    }
}

fn ask() -> Option<String> {
    print!("{MENU}\nChoisis 1-6, C, W, L, F, S ou Q : ");
    let _ = io::stdout().flush();
    let mut line = String::new();
    if io::stdin().read_line(&mut line).unwrap_or(0) == 0 {
        return None;
    }
    let pick = line.trim().to_uppercase();
    if pick.is_empty() || pick == "Q" {
        return None;
    }
    Some(pick)
}

fn main() -> ExitCode {
    set_title(TITLE);
    let dir = launcher_dir();
    let script = dir.join("scripts").join("play-gta6-framegen.ps1");
    if !script.is_file() {
        println!("Introuvable : {}", script.display());
        println!("Garde PLAY_FRAMEGEN.exe dans le dossier VIctory-NVIDIA, a cote de scripts\\.");
        pause();
        return ExitCode::FAILURE;
    }

    let pick = match env::args().skip(1).next() {
        Some(arg) => arg.trim().to_uppercase(),
        None => match ask() {
            Some(pick) => pick,
            None => return ExitCode::SUCCESS,
        },
    };

    let Some(extra) = script_args(&pick) else {
        println!("Choix inconnu : {pick} (attendu 1-6, l, f, s, check, warm ou q)");
        pause();
        return ExitCode::FAILURE;
    };

    let status = Command::new(powershell())
        .arg("-NoProfile")
        .arg("-ExecutionPolicy")
        .arg("Bypass")
        .arg("-File")
        .arg(&script)
        .args(&extra)
        .current_dir(&dir)
        .status();

    let code = match status {
        Ok(status) => status.code().unwrap_or(1),
        Err(err) => {
            println!("Impossible de lancer PowerShell : {err}");
            1
        }
    };
    pause();
    ExitCode::from(code.clamp(0, 255) as u8)
}
