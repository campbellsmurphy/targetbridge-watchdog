#!/bin/zsh
# Pause TargetBridge while a Screen Sharing (VNC) viewer is connected to this Mac.
#
# With the receivers attached, Screen Sharing sends every display as one wide
# canvas, so a phone viewer sees the real screen as a sliver. While an inbound
# connection to local port 5900 is established, quit the sender so only the
# built-in display remains. Once no viewer has been connected for GRACE seconds,
# relaunch it and arm the sender reconnect agent (pending.<ip> = 1) for each
# receiver that was streaming, since that agent treats a quit sender as off.
# Only a sender this script quit is relaunched.

GRACE=${GRACE:-15}
DIR="$HOME/Library/Application Support/targetbridge-vnc-pause"
LOG="$DIR/vnc-pause.log"
RECONNECT_DIR="$HOME/Library/Application Support/targetbridge-m5-reconnect"
mkdir -p "$DIR"
log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" >> "$LOG"; }

viewer=$(netstat -an -p tcp | awk '$6 == "ESTABLISHED" && $4 ~ /\.5900$/ {print $5; exit}')
now=$(date +%s)

if [[ -n "$viewer" ]]; then
  rm -f "$DIR/gone-since"
  if pgrep -x TargetBridge >/dev/null; then
    netstat -an -p tcp | awk '$6 == "ESTABLISHED" && $5 ~ /\.54321$/ {sub(/\.54321$/, "", $5); print $5}' | sort -u > "$DIR/streaming"
    osascript -e 'quit app "TargetBridge"' >/dev/null 2>&1
    for i in {1..10}; do pgrep -x TargetBridge >/dev/null || break; sleep 0.5; done
    pkill -x TargetBridge 2>/dev/null
    touch "$DIR/paused"
    log "viewer $viewer connected: TargetBridge quit"
  fi
  exit 0
fi

[[ -f "$DIR/paused" ]] || exit 0
[[ -f "$DIR/gone-since" ]] || { print $now > "$DIR/gone-since"; exit 0; }
(( now - $(<"$DIR/gone-since") >= GRACE )) || exit 0
open -ga TargetBridge
for ip in $(<"$DIR/streaming"); do print 1 > "$RECONNECT_DIR/pending.$ip"; done
log "no viewer for ${GRACE}s: TargetBridge relaunched, reconnect armed for: $(tr '\n' ' ' < "$DIR/streaming")"
rm -f "$DIR/paused" "$DIR/gone-since" "$DIR/streaming"
