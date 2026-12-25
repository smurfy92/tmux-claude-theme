#!/usr/bin/env bash
# Test de bout en bout de la section clavier de tmux.conf : un client réel (expect)
# tape des touches sur un serveur tmux isolé (-L kb), disposition forcée par
# TMUX_KBD_LAYOUT. Nécessite ~/.tmux/scripts/kbd-layout.sh (install.sh).
# Usage : tests/keyboard.sh [chemin de tmux.conf]
ROOT="$(cd "$(dirname "$0")" && pwd)"
CONF="${1:-$ROOT/../tmux.conf}"
EXP="$ROOT/keyboard/attach.exp"
K() { tmux -L kb "$@"; }
chk() { K show -gv @hit 2>/dev/null; }
run() {
  K set -g @hit none
  K set-environment -g TMUX_KBD_LAYOUT "$1"; shift
  expect -f "$EXP" "$@" >/dev/null 2>&1
}
pane() { K capture-pane -p -t t; }
K kill-server 2>/dev/null
K -f "$CONF" new-session -d -s t -x 120 -y 30 'zsh -f'
load_err="$(K source-file "$CONF" 2>&1)"
for b in a 1 z w q c 6 ','; do K bind -T prefix "$b" set -g @hit "$b"; done
fail=0
expect_eq() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 : obtenu « $2 », attendu « $3 »"; fail=1; fi; }

expect_eq "la conf se charge sans erreur" "$load_err" ""

run azerty @ q;   expect_eq "AZERTY @ q (position du A) → prefix a" "$(chk)" a
run azerty @ '&'; expect_eq "AZERTY @ & (position du 1) → prefix 1" "$(chk)" 1
run azerty @ w;   expect_eq "AZERTY @ w (position du Z) → prefix z" "$(chk)" z
run azerty @ a;   expect_eq "AZERTY @ a (position du Q) → prefix q" "$(chk)" q
run azerty @ c;   expect_eq "AZERTY @ c (touche identique, Any) → prefix c" "$(chk)" c
run qwerty '`' a; expect_eq "QWERTY \` a → prefix a" "$(chk)" a
K send-keys -t t C-u; K clear-history -t t
run qwerty 'x@y.fr'; expect_eq "QWERTY : x@y.fr s'écrit tel quel" "$(pane | grep -o 'x@y.fr' | head -1)" "x@y.fr"
expect_eq "QWERTY : @ ne déclenche aucun raccourci" "$(chk)" none
K send-keys -t t C-u; K clear-history -t t
run azerty @ @; expect_eq "AZERTY : @@ écrit @" "$(pane | grep -o '% @$' | head -1 | cut -c3-)" "@"
K send-keys -t t C-u; K clear-history -t t
run pc '²' q;   expect_eq "Français PC ² q (position du A) → prefix a" "$(chk)" a
run pc '²' '&'; expect_eq "Français PC ² & (position du 1) → prefix 1" "$(chk)" 1
run pc '²' -;   expect_eq "Français PC ² - (position du 6) → prefix 6" "$(chk)" 6
run pc '²' c;   expect_eq "Français PC ² c (touche identique, Any) → prefix c" "$(chk)" c
run pc "²" ";";  expect_eq "Français PC ² ; (position de la virgule) → prefix ," "$(chk)" ,
run pc 'x@y.fr'; expect_eq "Français PC : x@y.fr s'écrit tel quel" "$(pane | grep -o 'x@y.fr' | head -1)" "x@y.fr"
expect_eq "Français PC : @ ne déclenche aucun raccourci" "$(chk)" none
K send-keys -t t C-u; K clear-history -t t
run pc '²' '²'; expect_eq "Français PC : ²² écrit ²" "$(pane | grep -o '% ²$' | head -1 | cut -c3-)" "²"
K kill-server
exit $fail
