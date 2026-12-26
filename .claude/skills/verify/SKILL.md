---
name: verify
description: Vérifie le thème de bout en bout (shellcheck, fixtures, puis chargement réel dans un tmux isolé avec contrôle du rendu). À utiliser avant de livrer un changement de comportement de tmux.conf, des scripts ou du hook ; pas pour un changement de docs ou de tests seuls.
user-invocable: true
---

Ne touche jamais au tmux de l'utilisateur : socket privé, `HOME` temporaire, et aucune commande `tmux` hors du bloc. Avec le vrai `HOME`, `cc-states.sh` purgerait `~/.claude/state/`. Ne lance ni `install.sh`, ni `setup-hooks.sh`, ni `tests/keyboard.sh` (socket fixe `kb`).

Depuis la racine du dépôt, d'abord comme la CI :

```bash
shellcheck scripts/*.sh hooks/*.sh install.sh setup-hooks.sh test.sh tests/keyboard.sh tests/bin/* && ./test.sh
```

Puis le vrai thème, **en un seul appel** (le nettoyage dépend de `$$`) :

```bash
bash <<'EOF'
unset TMUX TMUX_PANE; T="$(mktemp -d)"; S="verify-$$"; fail=0
trap 'tmux -L "$S" kill-server 2>/dev/null; rm -rf "$T"' EXIT
export HOME="$T" TMUX_TMPDIR="$T"   # même un `tmux` nu reste dans le bac à sable
mkdir -p "$T/.tmux/plugins/tpm" "$T/.claude/hooks"; ln -s "$PWD/scripts" "$T/.tmux/scripts"
printf '#!/bin/sh\n' > "$T/.tmux/plugins/tpm/tpm"; chmod +x "$T/.tmux/plugins/tpm/tpm"
t() { tmux -L "$S" -f /dev/null "$@" </dev/null; }
ok() { if printf '%s' "$2" | grep -qE -- "$3"; then echo "ok   $1"; else echo "FAIL $1 : « $2 »"; fail=1; fi; }
barre() { t resize-window -t vue: -x "$1" -y 12; t run-shell '~/.tmux/scripts/cc-states.sh >/dev/null'
  sleep 1; t refresh-client -S -t "$C"; sleep 1; L="$(t capture-pane -p -t vue: | tail -1)"; echo "     $1 col. |$L|"; }
t new-session -d -s demo -n projet -x 120 -y 20 sh || exit 1
ok "conf chargée sans erreur" "[$(t source-file "$PWD/tmux.conf" 2>&1)]" '^\[\]$'
ok "options du thème" "$(t show -gv prefix) $(t show -gv status-right-length) $(t show -gv status-style)" '^` 120 bg=#1e1e2e,fg=#cdd6f4$'
# Un vrai client, affiché dans une seconde session du même serveur privé.
t new-session -d -s vue -x 120 -y 12 "env -u TMUX tmux -L $S attach -t demo"
t set -t vue status off; t select-pane -t vue: -T ''; sleep 1
C="$(t list-clients -F '#{client_name}' | head -1)"; P="$(t display -p -t demo: '#{pane_id}')"
barre 120; ok "sans Claude : ni badge ni alerte" "$L" '^ demo +0:projet +[0-9]+/[0-9]+ +[0-9]+:[0-9]+ *$'
ok "sans Claude : état shell" "$(t show -wv -t demo: @cc_state)" '^shell$'
t select-pane -t "$P" -T '✳ Fini'; t run-shell "TMUX_PANE=$P '$PWD/hooks/cc-state-hook.sh' waiting refresh </dev/null"
barre 120; ok "hook waiting : badge" "$L" '◆ 1'
t send-keys -t vue: '`' w; sleep 1; ok "prefix + w" "$(t capture-pane -p -t vue:)" '◆ waiting projet'; t send-keys -t vue: q
barre 40; ok "40 colonnes : badge et heure" "$L" '◆ 1 .*[0-9]+:[0-9]+'
t set -p -t "$P" @cc_perimeter essai; t set -p -t "$P" @cc_perimeter_pid $$; ln -s /nonexistent "$T/.claude/hooks/cc-state-hook.sh"
barre 120; ok "périmètre et lien de hook cassé" "$L" '⟨essai⟩ .*essai 1 .*◆ 1 .*⚠ hook'
ok "aucun style qui fuit" "[$(printf '%s' "$L" | grep -oE '#\[|#\{|bold\]')]" '^\[\]$'
exit $fail
EOF
```

Adapte ensuite le bloc pour exercer ce que tu as changé : hook `work` ou `idle`, titre braille, window scindée, moins de 40 colonnes, `prefix + a`. Regarde les lignes affichées, pas seulement les « ok ».

Dis ce qui a été lancé et ce que ça a montré. Si ça ne démarre pas, donne l'erreur.
