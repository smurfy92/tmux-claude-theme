#!/bin/sh
# Usage : kbd-layout.sh azerty|pc — code de sortie 0 si la disposition clavier macOS
# active est celle demandée, 1 sinon.
#   azerty : « ABC – AZERTY »      pc : « Français – PC »
# Appelé par tmux à chaque appui sur @ ou ² (≈ 15 ms) : voir la section prefix de tmux.conf.
# TMUX_KBD_LAYOUT=azerty|pc|qwerty force la disposition (tests).
if [ -n "${TMUX_KBD_LAYOUT:-}" ]; then
  [ "$TMUX_KBD_LAYOUT" = "$1" ]
  exit
fi
case "$1" in
  azerty) pat='ABC-AZERTY' ;;
  pc) pat='French-PC' ;;
  *) exit 2 ;;
esac
defaults read com.apple.HIToolbox AppleSelectedInputSources 2>/dev/null | grep -q -- "$pat"
