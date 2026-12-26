# Sécurité

Configuration tmux et scripts Bash locaux, exécutés avec les droits de l'utilisateur. Aucun service, aucun compte, aucun secret propre au projet.

## Ce qui est protégé

(Liste déduite du code, à confirmer.)

- **La configuration de l'utilisateur** : `~/.tmux.conf` et `~/.claude/settings.json`, que l'installation modifie.
- **Le contenu des panes** : `cc-states.sh` lit l'écran de certaines sessions pour détecter une attente. Il n'en écrit rien sur disque et n'envoie rien lui-même sur le réseau.
- **La barre tmux** : une valeur venue d'ailleurs ne doit pas y injecter de format.

## Contre qui

- Un autre outil local qui pose une option de périmètre malformée, par erreur ou non : nom limité à `^[a-z0-9][a-z0-9-]{0,31}$`, PID numérique et vivant.
- Une erreur d'installation : sauvegarde `.bak.<horodatage>` avant modification, JSON validé après la fusion des hooks. Limite : un `~/.tmux.conf` qui est déjà un lien symbolique est remplacé sans sauvegarde du lien.

## Ce qui est accepté

- **Un programme malveillant sous le même compte** : il peut déjà modifier `~/.tmux.conf`, les fichiers d'état et tmux (déduit du code, à confirmer).
- **Les états sont indicatifs** : le texte d'un pane ou un fichier de `~/.claude/state/` peut provoquer un faux `waiting`. Seul l'affichage et la cible de `prefix + a` en dépendent.
- **Les dépendances ne sont pas épinglées** : `install.sh` clone la dernière version de tpm, qui installe les plugins depuis GitHub (déduit du code, à confirmer).
- **Les liens symboliques pointent vers le dépôt** : tout changement du clone, `git pull` compris, s'applique à la configuration active. Relire avant de mettre à jour.

## Règles à tenir

1. N'afficher aucune valeur externe dans le badge sans la valider par liste blanche (fixtures 15 et 18).
2. Ne pas écrire le contenu des panes sur disque et ne rien envoyer sur le réseau depuis les scripts d'état et le hook (déduit du code, à confirmer).
3. Sauvegarder avant de modifier un fichier de l'utilisateur ; ne retirer de `settings.json` que les entrées `cc-state-hook.sh`.
4. Ne jamais commiter de sauvegarde `*.bak.*` : une copie de `settings.json` peut contenir des secrets (déduit du code, à confirmer).
5. Tester avec un `HOME` temporaire et un socket tmux privé, jamais sur le serveur en cours d'utilisation.
