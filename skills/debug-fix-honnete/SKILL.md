---
name: debug-fix-honnete
description: >-
  Diagnose, fix, and verify software defects without band-aids, swallowed errors,
  weakened tests, or hidden technical debt. Use whenever asked to debug, fix a bug,
  make tests pass, resolve an API/DB integration issue, or perform behavior-changing refactoring.
---

# Debug & Root-Cause Fix Discipline

Workflow conçu collectivement (Claude, ChatGPT, DeepSeek & Gemini) pour empêcher les correctifs superficiels sur les projets web/mobile/backend (JS/TS, PHP/MySQL, Flutter/Dart, Python, Windows PowerShell).

## 1. Contexte & reproduction
1. Vérifier `git status --short` pour ne jamais écraser les changements en cours de l'utilisateur.
2. Lire le fichier de configuration réel (`package.json`, `composer.json`, `pubspec.yaml`, `Makefile`) pour identifier les vraies commandes de test, lint et build.
3. Reproduire l'échec quand c'est possible et noter la commande exacte, son code de sortie et la sortie d'erreur. Si impossible, expliquer pourquoi.

## 2. Diagnostic avant édition
Consigner avant de modifier du code :
- Comportement attendu vs observé et mécanisme de panne (`fichier:ligne`).
- Couche fautive réelle (validation, frontend, contrôleur/API, base de données) — corriger au mauvais étage est un `WORKAROUND` déguisé.
- Niveau de certitude : `CONFIRMED` (reproduit et prouvé), `PROBABLE` (indices sans preuve complète), ou `UNKNOWN`.

## 3. Correctif minimal & contrôles par stack
Privilégier la correction de cause racine ; sinon le plus petit correctif sûr, ou un `WORKAROUND` explicite avec risques et condition de retrait.
- **Contrats Fullstack (Frontend ↔ API ↔ DB)** : vérifier noms/types des champs JSON, codes HTTP, valeurs nullables, autorisations, et ne jamais remplacer une validation serveur (PHP/API) par une validation client (JS).
- **PHP / MySQL** : requêtes préparées, transactions sur écritures multi-tables, charset `utf8mb4`, pas de `DROP`/`ALTER` destructif sans plan de rollback.
- **Flutter / Dart** : vérifier `mounted` avant `setState` après `await`, éviter `unawaited` / `late` / `!` injustifiés, penser à `flutter clean` si un cache masque le résultat.
- **JS / TS** : éviter `as any`, `unknown as T`, `!`, `Promise.catch(() => {})` et mocks qui renvoient un succès vide quand la dépendance échoue.
- **PowerShell 5.1 (Windows)** : éviter `-ErrorAction SilentlyContinue`/`2>$null` silencieux ; utiliser `Out-File -Encoding utf8` (pas l'UTF-16 par défaut).

## 4. Vérification & cas négatifs
1. Relancer la reproduction / le test qui échouait (et ajouter un test de non-régression qui échoue sans le fix lorsqu'un harnais de test existe).
2. Vérifier au moins les cas négatifs pertinents (données manquantes/invalides, utilisateur non autorisé, erreur serveur/DB) et les comportements voisins.
3. Un build vert ou un analyseur statique (`tsc`, `php -l`, `flutter analyze`) ne prouve pas le comportement runtime : indiquer le niveau réellement vérifié (`unit` / `integration` / `e2e` / `manual`).

## 5. Audit mécanique du diff (Windows PowerShell)
Exécuter le scanner sur le diff (stagé + non stagé) et les fichiers sources non suivis (y compris blocs `catch`/`except` multi-lignes) avant de conclure :
```powershell
powershell -ExecutionPolicy Bypass -File "$env:USERPROFILE\.gemini\config\plugins\honest-engineering\skills\debug-fix-honnete\scripts\scan-diff.ps1"
```
Inspecter tout hit (`git diff --unified=0` et `git diff --check`) : un motif détecté est un signal de revue, pas un interdit absolu — le retirer ou le justifier explicitement.

## 6. Rapport final (strictement factuel)
- **Statut** : `VERIFIED` / `PARTIALLY VERIFIED` (<niveau>) / `NOT VERIFIED`
- **Cause** : mécanisme + `CONFIRMED` / `PROBABLE` / `UNKNOWN`
- **Correctif / Workarounds** : fichiers modifiés et approche (ou `WORKAROUND` + cause non traitée)
- **Vérification** : commandes exactes exécutées et résultats réels (ou commande à lancer)
- **Non couvert & dette restante** : cas non testés, risques connus (ou `aucune`)
