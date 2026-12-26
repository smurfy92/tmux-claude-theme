# Changelog

Les changements notables de ce projet sont consignés ici.

Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) et les versions
suivent le [versionnage sémantique](https://semver.org/lang/fr/).

## [Unreleased]

## [1.0.0] — 2026-12-26

Première version publiée.

### Added

- Thème Catppuccin Mocha complet pour tmux (≥ 3.2), sans plugin de thème.
- État de chaque session Claude Code dans `choose-tree` (`prefix + w` et `prefix + s`) : `waiting`, `work`, `idle` ou `shell`.
- Badge dans la status bar : nombre de sessions qui attendent une réponse et nombre de sessions au travail. Rien ne s'affiche quand tout est calme.
- `prefix + a` : saut vers la prochaine session en attente.
- Détection par les hooks Claude Code, avec mise à jour immédiate du badge. Sans hooks, l'état est déduit du titre et du contenu du pane.
- Sessions d'arrière-plan reprises par `claude attach` : leur état est reconnu malgré l'absence de titre.
- Garde-fous : un état `work` ou `waiting` de plus d'une heure est ignoré, les fichiers d'état des panes fermés sont supprimés, et un lien de hook cassé affiche `⚠ hook`.
- Périmètre du plugin intersession sur l'onglet, dans `choose-tree` et dans la status bar. Seules les sessions vivantes sont affichées, et rien ne change sans le plugin.
- Claviers AZERTY sur macOS : préfixe `@` (ABC – AZERTY) ou `²` (Français – PC), et raccourcis selon la position des touches.
- `install.sh` et `setup-hooks.sh`, relançables : la configuration tmux et les réglages Claude Code existants sont sauvegardés avant modification.

[Unreleased]: https://github.com/smurfy92/tmux-claude-theme/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/smurfy92/tmux-claude-theme/releases/tag/v1.0.0
