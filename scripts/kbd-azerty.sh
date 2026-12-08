#!/bin/sh
# Code de sortie 0 si la disposition clavier macOS active est AZERTY, 1 sinon.
# Appelé par tmux à chaque appui sur @ (≈ 15 ms) : voir la section clavier de tmux.conf.
# TMUX_KBD_LAYOUT=azerty|qwerty force le résultat (tests).
if [ -n "${TMUX_KBD_LAYOUT:-}" ]; then
  [ "$TMUX_KBD_LAYOUT" = azerty ]
  exit
fi
defaults read com.apple.HIToolbox AppleSelectedInputSources 2>/dev/null | grep -q AZERTY
