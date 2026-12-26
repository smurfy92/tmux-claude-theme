# Produit

## Pour qui

Pour qui fait tourner plusieurs sessions Claude Code en parallèle, une par fenêtre tmux, et perd le fil de « laquelle a besoin de moi ? ».

## À quoi ça sert

- Voir d'un coup d'œil l'état de chaque session : `waiting` (attend une réponse), `work`, `idle` ou `shell`.
- Aller directement à la prochaine session en attente (`prefix + a`).
- Savoir quelles sessions vivantes partagent un même périmètre, si le plugin intersession est installé.
- Avoir un tmux complet et cohérent sous palette Catppuccin Mocha.

## Principes

- **L'attente d'abord.** `waiting` est l'état le plus urgent : pastille rouge clignotante, cible de `prefix + a`.
- **Zéro bruit quand tout est calme.** Aucun badge sans session en attente ou au travail, ni périmètre à afficher.
- **Ne pas afficher une information périmée.** Un `work` ou `waiting` de plus d'une heure est ignoré, un périmètre n'apparaît que si son processus est vivant, et chaque passage recalcule tout.
- **Le signal fiable avant l'heuristique.** Les hooks Claude Code priment ; le titre et le contenu du pane complètent. Exception voulue : un menu ouvert à l'écran l'emporte sur un hook `idle`.
- **Tout est facultatif sauf tmux.** Sans hooks, sans `jq` ou sans plugin intersession, le reste fonctionne.
- **Une panne se voit.** Un lien de hook cassé affiche `⚠ hook`.
- **Léger.** Pas de daemon ; un seul appel tmux groupé par passage pour écrire les options.
- **Respecter la configuration existante.** L'installation sauvegarde avant de modifier et peut être relancée.

## Principes visuels

- Une couleur par sens : rouge `#f38ba8` pour l'attente, pêche `#fab387` pour le travail, vert `#a6e3a1` pour le repos, gris `#6c7086` pour le shell, jaune `#f9e2af` pour l'alerte de hook.
- Lavande `#b4befe` pour la structure (session, heure, sélection, pane actif) et le périmètre, sans couleur par nom de périmètre ; mauve `#cba6f7` pour la fenêtre courante.
- Fond `#1e1e2e`, texte `#cdd6f4` ; texte foncé sur les pastilles pleines.
- Chaque état a aussi un glyphe distinct (`◆`, `◐`, `●`, `○`), pour ne pas dépendre de la seule couleur (déduit du code, à confirmer).
- Seule la fenêtre courante figure dans la barre ; on navigue par `choose-tree`.

## Ce que le produit ne fait pas

- Il ne pilote pas Claude Code : il lit et affiche des états, sans répondre à la place de l'utilisateur (déduit du code, à confirmer).
- Il n'écrit pas les périmètres : il lit les options posées par le plugin intersession.
- Il ne garantit pas la détection d'une question libre en fin de tour : aucun hook ne la signale, l'heuristique peut se tromper.
- Il n'utilise aucun plugin de thème et ne propose pas d'autre palette (déduit du code, à confirmer).
- Il n'adapte pas les raccourcis à d'autres dispositions que QWERTY, « ABC – AZERTY » et « Français – PC » ; la détection AZERTY est propre à macOS.
