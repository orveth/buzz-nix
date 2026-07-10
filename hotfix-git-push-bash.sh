#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# HOTFIX: buzz-relay git-push fails with
#   remote: env: 'bash': No such file or directory
#   ! [remote rejected] main -> main (pre-receive hook declined)
#
# Cause: the relay's git pre-receive hook is `#!/usr/bin/env bash`
# (crates/buzz-relay/src/api/git/hook.rs), but the buzz-relay systemd service
# PATH has only git + postgresql — no bash — so `env` can't find bash.
#
# This appends bash to the service PATH via a systemd drop-in and restarts.
# NO rebuild / NO redeploy → SAFE against the pre-1321 multi-tenant brick gate.
# Reversible: rm the drop-in, daemon-reload, restart.
#
# RUN AS ROOT, ON THE AWS RELAY BOX (buzzrelay.orveth.dev). NOT turtle.
# Side effect: `systemctl restart buzz-relay` = a brief comms blip; agents
# reconnect automatically.
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

# 1. Resolve bash's bin dir on this box (bash-interactive is present in the store).
BASHBIN="$(dirname "$(readlink -f /run/current-system/sw/bin/bash)")"
echo "bash bin dir : $BASHBIN"

# 2. Read the service's CURRENT PATH (set by the nix module `path` = git+postgresql),
#    so we APPEND bash rather than clobber git (which smart-HTTP needs).
CURPATH="$(systemctl show buzz-relay -p Environment --value 2>/dev/null | tr ' ' '\n' | sed -n 's/^PATH=//p' | head -1)"
echo "current PATH : ${CURPATH:-<none found>}"

# 3. Write the drop-in (append bash; fall back to system profile if PATH was unset).
install -d /etc/systemd/system/buzz-relay.service.d
printf '[Service]\nEnvironment=PATH=%s:%s\n' "${CURPATH:-/run/current-system/sw/bin}" "$BASHBIN" \
  > /etc/systemd/system/buzz-relay.service.d/10-bash-path.conf
echo "wrote drop-in:"
cat /etc/systemd/system/buzz-relay.service.d/10-bash-path.conf

# 4. Apply.
systemctl daemon-reload
systemctl restart buzz-relay

# 5. Verify bash is now on the service PATH.
NEWPATH="$(systemctl show buzz-relay -p Environment --value | tr ' ' '\n' | sed -n 's/^PATH=//p' | head -1)"
echo "new PATH     : $NEWPATH"
if command -v bash >/dev/null && printf '%s' "$NEWPATH" | grep -q "$BASHBIN"; then
  echo "OK: bash is on the buzz-relay PATH. Retry the git push."
else
  echo "WARN: bash not confirmed on PATH — inspect before retrying."
fi

# Reverse this hotfix with:
#   rm /etc/systemd/system/buzz-relay.service.d/10-bash-path.conf
#   systemctl daemon-reload && systemctl restart buzz-relay
