#!/usr/bin/env bash
# Classe chaque window tmux selon l'état de la session Claude Code qu'elle contient,
# stocke le résultat dans l'option window @cc_state (lue par choose-tree),
# ET imprime sur stdout un badge récapitulatif pour la status bar.
#
# États : waiting | work | idle | shell
#
# Deux sources, combinées (la plus fiable d'abord) :
#  A) HOOKS Claude Code -> fichier ~/.claude/state/<pane_id> (voir hooks/cc-state-hook.sh
#     + setup-hooks.sh). Donne un signal `waiting` fiable et instantané sur les
#     demandes de PERMISSION. Présent seulement pour les sessions démarrées après
#     l'installation des hooks.
#  B) HEURISTIQUE titre/contenu (fallback universel, marche sans hooks) :
#     - titre braille animé        -> work
#     - titre vide / shell zsh      -> shell, sauf si la commande est Claude Code :
#       `claude attach` (session d'arrière-plan) ne pose aucun titre et ses hooks
#       tournent hors du pane, l'état vient alors de `claude agents --json`
#     - titre ✳ -> tour terminé : on regarde le contenu pour distinguer
#         * menu interactif (Esc to cancel / ❯ 1.)         -> waiting
#         * dernière prose finissant par une question « ? » -> waiting (probable)
#         * sinon                                            -> idle
#
# Le cas « tour fini par une question libre » n'est PAS distinguable par les hooks
# (Stop se déclenche pareil que la session soit finie ou en attente d'une réponse) :
# c'est la lacune signalée à Anthropic, couverte ici par l'heuristique (B).
#
# Double usage :
#   - bind w/s : run-shell "...cc-states.sh >/dev/null"  -> pose @cc_state avant choose-tree
#   - status-right : #(...cc-states.sh)                  -> rafraîchit + badge (toutes les 5s)

set -u

STATE_DIR="$HOME/.claude/state"
HOOK_DST="$HOME/.claude/hooks/cc-state-hook.sh"
STALE_AFTER=3600   # secondes avant de ne plus faire confiance à un hook work/waiting
now="$(date +%s)"
waiting=0
work=0
seen_windows=""   # fenêtres vues par list-windows, une « S:I » par ligne
# Tous les `set` de la passe sont accumulés ici, séparés par « ; », puis envoyés en
# UN seul appel tmux à la fin : un fork par fenêtre coûtait ~14 ms chacun, à chaque
# rafraîchissement de la barre et avant chaque choose-tree.
sets=()

# Garde-fou : si le lien du hook est cassé (ex. dépôt déplacé), les hooks Claude
# Code échouent en silence et les états se figent sans qu'on s'en aperçoive.
# On l'affiche dans la barre plutôt que de laisser dériver (-x suit le symlink).
hook_broken=0
[ -L "$HOOK_DST" ] && [ ! -x "$HOOK_DST" ] && hook_broken=1

# Purge des fichiers d'état orphelins : le hook `end` les supprime à la fin propre
# d'une session, mais un crash ou un pane tué laisse des restes. On retire ceux
# dont le pane n'existe plus dans le serveur tmux.
if [ -d "$STATE_DIR" ]; then
  live_panes=" $(tmux list-panes -a -F '#{pane_id}' 2>/dev/null | tr '\n' ' ') "
  for f in "$STATE_DIR"/%*; do
    [ -e "$f" ] || continue
    case "$live_panes" in
      *" ${f##*/} "*) ;;
      *) rm -f "$f" ;;
    esac
  done
fi

# Heuristique « tour fini par une question » sur le contenu d'un pane.
# Renvoie 0 (vrai) si la dernière prose de Claude contient un « ? ».
ended_is_question() {
  printf '%s\n' "$1" \
    | grep -vE '^[[:space:]]*[─❯✻※✔◼◻☐•]' \
    | grep -vE '🤖|💰|Model:|cwd:|Context:|Ctx\(u\)|Weekly:|auto mode|[0-9]+ tasks|/goal|Session:|Cost:|for shortcuts|to navigate|to select|to cancel|How is Claude doing|Tips for getting started|Whats new|release-notes' \
    | grep -vE '^[[:space:]]*$' \
    | tail -3 | grep -q '?'
}

# État d'un pane Claude Code SANS titre (« claude attach <id> » d'une session
# d'arrière-plan). $1 = pane_id, $2 = contenu affiché. Imprime waiting | work | idle.
# `claude agents` coûte ~0,1 s : il n'est appelé que s'il existe un tel pane.
untitled_claude_state() {
  local tty id status=""
  if printf '%s' "$2" | grep -qE 'Esc to cancel|Enter to select|Do you want|❯ [0-9]'; then
    echo waiting; return
  fi
  tty="$(tmux display-message -p -t "$1" '#{pane_tty}' 2>/dev/null)"
  id=""
  [ -n "$tty" ] && id="$(ps -t "${tty#/dev/}" -o args= 2>/dev/null \
    | sed -nE 's/^([^ ]*\/)?claude attach ([0-9a-f]+).*$/\2/p' | head -1)"
  if [ -n "$id" ]; then
    # Un objet JSON par ligne, puis le champ status de la session attachée.
    status="$(PATH="$PATH:$HOME/.local/bin" claude agents --json 2>/dev/null \
      | tr -d '\n' | tr '{' '\n' | grep -E "\"id\": *\"$id\"" \
      | sed -nE 's/.*"status": *"([a-z_]+)".*/\1/p' | head -1)"
  fi
  case "$status" in
    busy)    echo work ;;
    waiting) echo waiting ;;
    idle)    echo idle ;;
    *)       if ended_is_question "$2"; then echo waiting; else echo idle; fi ;;
  esac
}

# IMPORTANT : process substitution (et non un pipe) pour que les compteurs survivent.
while IFS='|' read -r sess idx pane cmd title; do
  # État éventuel posé par les hooks Claude Code pour ce pane.
  hookstate=""
  if [ -r "$STATE_DIR/$pane" ]; then
    { read -r hookstate; read -r hookts; } < "$STATE_DIR/$pane"
    # Péremption : un `work`/`waiting` sans hook depuis plus de STALE_AFTER s est
    # presque sûrement un événement manqué (Stop perdu, session figée…). On l'ignore
    # et on retombe sur l'heuristique. `idle` reste fiable quel que soit son âge.
    case "$hookstate" in
      work|waiting)
        if [ $((now - ${hookts:-0})) -gt "$STALE_AFTER" ]; then hookstate=""; fi ;;
    esac
  fi

  case "$title" in
    "")
      # Titre vide -> shell (on ignore un éventuel fichier d'état périmé), sauf si
      # Claude Code tourne dans le pane (tmux le nomme « claude » ou « 2.1.348 »).
      case "$cmd" in
        claude|[0-9]*.[0-9]*.[0-9]*)
          state="$(untitled_claude_state "$pane" "$(tmux capture-pane -t "${sess}:${idx}" -p 2>/dev/null)")"
          case "$state" in
            waiting) waiting=$((waiting + 1)) ;;
            work)    work=$((work + 1)) ;;
          esac
          ;;
        *) state="shell" ;;
      esac
      ;;
    "✳"*)
      # Tour terminé. Ordre de confiance :
      #   1. hook waiting/work  -> fiable, on prend tel quel.
      #   2. MENU interactif à l'écran (Esc to cancel / ❯ 1. …) -> vraie attente
      #      bloquante, prime même sur un hook `idle` (un menu est réellement ouvert).
      #   3. hook idle  -> Stop/SessionStart fiable : idle. On NE se fie PLUS au simple
      #      « ? » (faux positifs : « ? for shortcuts », question déjà répondue…).
      #   4. aucun hook (session hors périmètre) -> fallback : prose finissant par
      #      « ? » = attente probable.
      if [ "$hookstate" = "waiting" ]; then
        state="waiting"; waiting=$((waiting + 1))
      elif [ "$hookstate" = "work" ]; then
        state="work"; work=$((work + 1))
      else
        content="$(tmux capture-pane -t "${sess}:${idx}" -p 2>/dev/null)"
        if printf '%s' "$content" | grep -qE 'Esc to cancel|Enter to select|Do you want|❯ [0-9]'; then
          state="waiting"; waiting=$((waiting + 1))
        elif [ "$hookstate" = "idle" ]; then
          state="idle"
        elif ended_is_question "$content"; then
          state="waiting"; waiting=$((waiting + 1))
        else
          state="idle"
        fi
      fi
      ;;
    *)
      # Titre non vide ne commençant pas par ✳.
      # Shell pur -> shell ; sinon session Claude avec spinner braille -> work.
      case "$cmd" in
        zsh|bash|fish|sh|-zsh|-bash) state="shell" ;;
        *)                           state="work"; work=$((work + 1)) ;;
      esac
      ;;
  esac

  sets+=(set -w -t "${sess}:${idx}" @cc_state "$state" \;)
  seen_windows="${seen_windows}${sess}:${idx}
"
done < <(tmux list-windows -a -F '#{session_name}|#{window_index}|#{pane_id}|#{pane_current_command}|#{pane_title}')

# Périmètre intersession : le plugin pose sur le pane de chaque session Claude Code
# les options @cc_perimeter (nom) et @cc_perimeter_pid (PID de la session). On ne
# retient un pane que si le nom est conforme et le PID vivant : une session morte
# n'affiche jamais un périmètre périmé, et un nom hors charte (ex. « #[fg=red] »)
# ne peut pas injecter de format dans la barre.
# bash 3.2 (macOS) : pas de tableau associatif, on accumule des lignes « fenêtre|nom ».
#
# Sessions groupées (new-session -t) : list-panes -a liste un pane une fois par
# session qui le montre (a:1|%5 et b:1|%5), et a:1 / b:1 sont la MÊME fenêtre.
#  - valid_panes garde toutes ces lignes : chaque alias reçoit la même valeur, alors
#    qu'un set -wu via l'alias sans pane effacerait la valeur posée via l'autre ;
#  - badge_names ne compte un pane qu'une fois (dédoublonné par pane_id).
valid_panes=""
badge_names=""
seen_pane_ids=" "
while IFS='|' read -r pwin pane_id per pid; do
  # Nom : ^[a-z0-9][a-z0-9-]{0,31}$ (classes énumérées, indépendantes de la locale).
  case "$per" in
    ""|-*|*[!abcdefghijklmnopqrstuvwxyz0123456789-]*) continue ;;
  esac
  [ "${#per}" -le 32 ] || continue
  # PID : chiffres seulement, et pas 0 (kill -0 0 viserait le groupe de processus).
  case "$pid" in
    ""|0*|*[!0123456789]*) continue ;;
  esac
  # kill -0 échoue aussi (EPERM) pour un processus vivant d'un autre utilisateur :
  # ps tranche alors sur l'existence.
  kill -0 "$pid" 2>/dev/null || ps -p "$pid" >/dev/null 2>&1 || continue
  valid_panes="${valid_panes}${pwin}|${per}
"
  case "$seen_pane_ids" in
    *" ${pane_id} "*) ;;
    *) seen_pane_ids="${seen_pane_ids}${pane_id} "
       badge_names="${badge_names}${per}
" ;;
  esac
done < <(tmux list-panes -a -F '#{session_name}:#{window_index}|#{pane_id}|#{@cc_perimeter}|#{@cc_perimeter_pid}' 2>/dev/null)

# @cc_perimeter_ok sur CHAQUE fenêtre vue, à chaque passage : posée si la fenêtre a
# au moins un pane valide, retirée sinon. Un passage = un état complet, aucune
# valeur périmée ne survit. Un nom n'y figure qu'une fois, même si plusieurs sessions
# du même périmètre partagent la fenêtre (le badge, lui, les compte toutes).
while IFS= read -r win; do
  [ -n "$win" ] || continue
  ok=""
  while IFS='|' read -r pwin per; do
    [ "$pwin" = "$win" ] || continue
    case " $ok " in
      *" ⟨${per}⟩ "*) ;;
      *) ok="${ok:+$ok }⟨${per}⟩" ;;
    esac
  done <<EOF
$valid_panes
EOF
  if [ -n "$ok" ]; then
    sets+=(set -w -t "$win" @cc_perimeter_ok "$ok" \;)
  else
    sets+=(set -wu -t "$win" @cc_perimeter_ok \;)
  fi
done <<EOF
$seen_windows
EOF

# Envoi groupé. tmux abandonne toute la suite au premier échec (fenêtre fermée entre
# list-windows et ici) : on rejoue alors commande par commande pour que les autres
# fenêtres soient quand même à jour.
if [ "${#sets[@]}" -gt 0 ]; then
  unset "sets[$((${#sets[@]} - 1))]"   # « ; » final
  if ! tmux "${sets[@]}" 2>/dev/null; then
    one=()
    for a in "${sets[@]}" ";"; do
      if [ "$a" = ";" ]; then
        tmux "${one[@]}" 2>/dev/null
        one=()
      else
        one+=("$a")
      fi
    done
  fi
fi

# Badge status bar : rien quand il n'y a personne en attente / au travail.
# - périmètres : « nom compteur » par périmètre vivant, triés par nom, en lavande
# - waiting : pastille rouge pleine + clignotement (impossible à louper)
# - work    : compteur pêche discret
out=""
if [ -n "$badge_names" ]; then
  per_counts="$(printf '%s' "$badge_names" | LC_ALL=C sort | uniq -c \
    | awk '{ printf "%s%s %s", (NR > 1 ? " · " : ""), $2, $1 }')"
  out="#[fg=#1e1e2e]#[bg=#b4befe] ${per_counts} #[default] "
fi
[ "$waiting" -gt 0 ] && out="${out}#[fg=#1e1e2e]#[bg=#f38ba8]#[bold]#[blink] ◆ ${waiting} #[default] "
[ "$work"    -gt 0 ] && out="${out}#[fg=#fab387]◐ ${work}#[default] "
[ "$hook_broken" -eq 1 ] && out="${out}#[fg=#f9e2af]#[bold]⚠ hook#[nobold]#[default] "
printf '%s' "$out"
