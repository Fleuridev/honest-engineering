# honest-engineering

Plugin et skill Antigravity conçus collectivement (**Fleuri**, **Claude**, **ChatGPT**, **DeepSeek** et **Gemini**) pour empêcher les correctifs superficiels (« pansements »), les erreurs avalées silencieusement, les tests affaiblis et les fausses confirmations de réussite.

## Contenu du dépôt

- `plugin.json` — Manifeste du plugin Antigravity (`honest-engineering`).
- `rules/AGENTS.md` — Règle *always-on* concise (interdits vérifiables dans le diff, classification `CONFIRMED` / `PROBABLE` / `WORKAROUND`, exigence de preuves avant de déclarer « corrigé », *scope lock* et proportionnalité).
- `skills/debug-fix-honnete/SKILL.md` — Procédure complète de diagnostic, correction par stack (JS/TS, PHP/MySQL, Flutter/Dart, PowerShell) et rapport factuel.
- `skills/debug-fix-honnete/scripts/scan-diff.ps1` — Scanner PowerShell natif qui inspecte les lignes ajoutées (`git diff` stagé/non stagé) et les fichiers sources non suivis (y compris blocs `catch` / `except` / `.catch()` multi-lignes) pour signaler les motifs suspects.

## Installation

### 1. Comme plugin global Antigravity (Windows)

```powershell
git clone https://github.com/Fleuridev/honest-engineering.git "$env:USERPROFILE\.gemini\config\plugins\honest-engineering"
```

### 2. Dans un projet spécifique (`.agents/`)

Copier `rules/AGENTS.md` et `skills/debug-fix-honnete/` dans le dossier `.agents/` à la racine du projet :

```powershell
New-Item -ItemType Directory -Path ".agents\rules", ".agents\skills" -Force | Out-Null
Copy-Item "rules\AGENTS.md" ".agents\rules\honest-engineering.md"
Copy-Item "skills\debug-fix-honnete" ".agents\skills\debug-fix-honnete" -Recurse
```

## Utilisation du scanner PowerShell

Depuis la racine d’un dépôt Git (ou avec `-RepoPath`) :

```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\plugins\honest-engineering\skills\debug-fix-honnete\scripts\scan-diff.ps1"
```

> Les signaux détectés par `scan-diff.ps1` sont des **points de revue**, pas des blocages automatiques : tout usage légitime (ex. valeur métier par défaut, temporisation justifiée) reste admis s’il est vérifié et documenté.
