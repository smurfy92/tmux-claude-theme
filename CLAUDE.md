# tmux-claude-theme

Thème tmux Catppuccin Mocha en Bash, qui affiche l'état des sessions Claude Code. Dépôt public.

- Pour qui, principes et choix visuels : [docs/PRODUCT.md](docs/PRODUCT.md)
- Modèle de menace et règles : [SECURITY.md](SECURITY.md)
- Fonctionnement détaillé, installation, raccourcis : [README.md](README.md) ; architecture : `.omm/`

## Commandes

```bash
shellcheck scripts/*.sh hooks/*.sh install.sh setup-hooks.sh test.sh tests/keyboard.sh tests/bin/*
./test.sh    # fixtures, faux tmux, HOME temporaire
```

La CI lance ces deux commandes. Avant de livrer un changement de comportement, lancer la skill `verify` : elle charge le thème dans un tmux isolé.

## Structure

- `tmux.conf` : palette, barre, raccourcis, tables AZERTY.
- `scripts/cc-states.sh` : classe les fenêtres, pose `@cc_state` et `@cc_perimeter_ok`, imprime le badge. `cc-jump.sh` : `prefix + a`. `kbd-layout.sh` : disposition clavier macOS.
- `hooks/cc-state-hook.sh` : écrit `~/.claude/state/<pane>`.
- `install.sh`, `setup-hooks.sh` : liens symboliques et fusion des hooks.
- `tests/` : faux binaires (`bin/`), cas (`fixtures/`), clavier (`keyboard.sh`, hors CI).

## Pièges

- **Ne pas tester sur le tmux en cours d'utilisation.** Lancé avec le vrai `HOME` contre un autre serveur, `cc-states.sh` supprime les fichiers d'état de `~/.claude/state/`, dont il ne voit pas les panes.
- **Si le thème est installé depuis ce clone, toute édition est active** : les fichiers installés sont des liens symboliques.
- **Pas de virgule dans un `#[...]` placé à l'intérieur d'un `#{?…}`** : tmux coupe dessus et du texte comme `bold]` s'affiche.
- **bash 3.2 (macOS)** : ni tableau associatif, ni `mapfile`.
- **Format `choose-tree` dupliqué** entre `bind w` et `bind s` : modifier les deux.
- **La barre se définit avant le lancement de tpm** : continuum ajoute son hook à `status-right`.
- **Une nouvelle commande `tmux` dans `cc-states.sh`** doit être servie par le faux `tests/bin/tmux`, sinon elle est ignorée en silence.
- `tests/keyboard.sh` ferme le serveur du socket fixe `kb` et exige `~/.tmux/scripts/kbd-layout.sh`.
