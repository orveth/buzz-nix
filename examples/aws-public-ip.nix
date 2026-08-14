# Example AWS NixOS host: buzz relay on a PUBLIC IP, no domain, no TLS.
#
# This is the "first light" / no-domain start described in docs/aws-deploy.md:
# the relay is exposed directly on :3000 over plain ws://, locked down to relay
# members, with media + git objects on MANAGED AWS S3 (not the bundled MinIO)
# and a daily Postgres dump to the same bucket. The box is disposable/resizable;
# all durable state is in Postgres + S3.
#
# The desktop app and CLI work over ws://<IP>:3000. The web UI needs a domain
# (browsers require a secure context, i.e. wss://) — when you want it, see the
# "WHEN YOU GET A DOMAIN" block at the bottom and docs/aws-deploy.md.
#
# ── How to use ────────────────────────────────────────────────────────────────
# Add this module to a nixosSystem alongside buzz-nix's module, e.g. in flake.nix:
#
#   nixosConfigurations.buzz-relay = nixpkgs.lib.nixosSystem {
#     system = "x86_64-linux";              # aarch64-linux for Graviton
#     modules = [
#       buzz-nix.nixosModules.default       # the buzz relay module
#       ./examples/aws-public-ip.nix        # this file
#     ];
#     specialArgs = { inherit nixpkgs; };   # for the amazon-image import below
#   };
#
# Replace every <PLACEHOLDER> and provide the secret files (see comments).
# ──────────────────────────────────────────────────────────────────────────────

{ config, lib, pkgs, modulesPath, buzz-web, buzz-relay-pkg, buzz-pair-relay-pkg, ... }:

{
  imports = [
    # Standard AWS / EC2 NixOS host profile (cloud-init, growpart, ENA, etc).
    # `modulesPath` resolves to your nixpkgs' nixos/modules, so this works
    # without threading nixpkgs through specialArgs.
    "${modulesPath}/virtualisation/amazon-image.nix"
  ];

  # ── The relay ───────────────────────────────────────────────────────────────
  services.buzz.relay = {
    enable = true;

    # TLS path: wss://buzzrelay.orveth.dev, Caddy on 80/443 in front, ACME-issued
    # Let's Encrypt cert. NIP-42 AUTH binds to relayUrl, which must equal the
    # public wss:// URL on tls.domain.
    relayUrl     = "wss://buzzrelay.orveth.dev";
    bindAddr     = "127.0.0.1:3000";           # only Caddy reaches the relay now
    openFirewall = false;                      # tls.enable opens 80/443 instead of 3000
    tls = {
      enable    = true;
      domain    = "buzzrelay.orveth.dev";
      acmeEmail = "damian@agi.cash";
    };

    # Backing datastores: provision Postgres + Redis + Typesense locally
    # (all bound to 127.0.0.1 by the module).
    provisionPostgresql = true;
    provisionRedis      = true;
    provisionTypesense  = true;
    # Typesense's admin key (raw key, one line; e.g. `openssl rand -hex 16`),
    # shared by the local Typesense and the relay. Read at runtime, never the store.
    typesenseApiKeyFile = "/run/secrets/buzz-typesense.key";   # REPLACE / provide file

    # OBJECT STORE: managed AWS S3, NOT the bundled MinIO (archived/unmaintained
    # upstream; see docs/aws-deploy.md). With provisionMinio = false the module
    # does NOT set BUZZ_S3_* for you — supply the full S3 config in environmentFile:
    #
    #   /run/secrets/buzz-relay.env
    #   ---------------------------------------------------------------
    #   BUZZ_RELAY_PRIVATE_KEY=<openssl rand -hex 32>   # 64 hex chars, stable relay identity
    #   BUZZ_S3_ENDPOINT=https://s3.<region>.amazonaws.com
    #   BUZZ_S3_BUCKET=<your-bucket>
    #   BUZZ_S3_ACCESS_KEY=<iam-access-key-id>          # S3-scoped IAM user
    #   BUZZ_S3_SECRET_KEY=<iam-secret-access-key>
    #   # optional: BUZZ_GIT_HOOK_HMAC_SECRET=<openssl rand -hex 32>   # >=32 chars
    #   ---------------------------------------------------------------
    provisionMinio  = false;
    environmentFile = "/run/secrets/buzz-relay.env";          # REPLACE / provide file

    # The git object-store conformance probe asserts S3 conditional-write behavior
    # (If-None-Match: * -> 412) at startup and is FATAL on failure. AWS S3 is
    # documented-good for this contract (see buzz-nix docs/aws-deploy.md and
    # README "AWS S3 supports the conditional PUT requirement"). The bucket is
    # in active use (media uploads + daily pg-backup confirmed PutObject works),
    # so flip the probe on to fail fast if IAM perms ever regress.
    conformanceProbe = true;

    # DESTRUCTIVE: the module's default applySchema=true wires a pgschema
    # ExecStartPre that diffs the live DB against schema/schema.sql and drops
    # anything "extra" — including the monthly partitions (events_YYYY_MM,
    # delivery_log_YYYY_MM) that the relay creates dynamically at runtime.
    # On 2026-06-18 a restart with applySchema=true issued
    #   DROP TABLE events_2026_06 CASCADE; DROP TABLE delivery_log_* CASCADE;
    # and wiped all chat history. The relay's own BUZZ_AUTO_MIGRATE is vestigial
    # (per module.nix comment), so on a pinned package this is safe to disable.
    # Re-enable deliberately if upgrading the relay introduces a real delta.
    applySchema            = false;

    # LOCKDOWN: anyone can connect, only members can publish/upload.
    # requireAuthToken is the LEGACY REST-API `X-Auth-Token: buzz_...` gate.
    # Buzz desktop signs uploads with kind:24242 Blossom events and never sends
    # that header, so leaving this true 401s every Blossom PUT. Membership is
    # enforced separately by requireRelayMembership below, which is the real gate.
    requireAuthToken       = false;
    requireRelayMembership = true;             # every authed request checked against relay_members
    ownerPubkey = "3874236ed1092de32a593df265b3079293e9e4239d7d6ede40a60490d3450d7d";
    # requireRelayMembership needs a stable signing key — provided above as
    # BUZZ_RELAY_PRIVATE_KEY in environmentFile.

    # URL stamped into `imeta` tags on uploaded blobs (Blossom). Without this,
    # the relay defaults to http://localhost:3000/media/<sha>, which is what
    # clients then advertise in their chat events — unreachable from any other
    # machine. Must be the public path that serves the blob (verified 200 OK
    # at https://buzzrelay.orveth.dev/media/<sha>.png).
    extraEnv.BUZZ_MEDIA_BASE_URL = "https://buzzrelay.orveth.dev/media";

    # Anon read of the git surface only: kind:30617 repo announcements +
    # info_refs / upload_pack (clone/fetch). Every other route — chat, DMs,
    # writes, receive_pack/push — stays gated by requireRelayMembership.
    # Requires the buzz relay to include hearth/anon-git-read (bridge.rs +
    # git/transport.rs + config.rs); a build without that patch just ignores
    # the env var.
    extraEnv.BUZZ_GIT_PUBLIC_READ = "true";

    # Push-gateway kill switch. Upstream #1770 flips the semantics of
    # BUZZ_PUSH_GATEWAY_DELIVERY_URL: UNSET now defaults to block's
    # push.buzz.xyz APNs gateway (on 628bde29, absent == disabled). Explicit
    # empty string means "disabled" on both old and new revs, so this line is
    # a no-op today and REQUIRED on any rev that includes #1770. Never remove
    # without checking the current rev's config.rs default.
    extraEnv.BUZZ_PUSH_GATEWAY_DELIVERY_URL = "";

    # Required on revs with #1901 (present at 5eb5f1ee): the SPA fallback —
    # including root `/` — is gated behind this flag. Without it the web UI
    # 404s and the live repo-browse surface dies. No-op on the open unit
    # (no BUZZ_WEB_DIR there).
    extraEnv.BUZZ_SERVE_GIT_WEB_GUI = "true";

    # Web UI: the buzz-web derivation (web/dist/ from the buzz monorepo, built
    # with pnpm + Vite) is wired in here. Relay serves index.html + assets via
    # tower's ServeDir with SPA fallback; reserved prefixes (/api, /media, /git,
    # /.well-known) stay routed to their handlers. With this set, hitting
    # https://buzzrelay.orveth.dev/ in a browser loads the SPA.
    extraEnv.BUZZ_WEB_DIR = "${buzz-web}";

    # Run the sqlx forward-only MIGRATOR on boot. REQUIRED from rev e18020a63
    # onward: main.rs gates run_migrations on this flag AND hard-refuses to open
    # the DB if BUZZ_AUTO_MIGRATE is off while a required migration (>= 0021,
    # the created_at fence-floor guard) is unapplied. The production `buzz` DB
    # sits at 0019, so without this the primary would fail to boot on e18020a63.
    #
    # SAFE, and NOT the destructive path: this runs sqlx's embedded MIGRATOR
    # (additive, forward-only — CREATE TABLE/FUNCTION/TRIGGER only in 0020-0024,
    # audited: zero DROP/TRUNCATE/DELETE). This is entirely separate from the
    # pgschema `applySchema` ExecStartPre (kept false above) that dropped the
    # runtime partitions on 2026-06-18. The open relay already runs with this on.
    extraEnv.BUZZ_AUTO_MIGRATE = "true";

    # Advertise the pairing sidecar's public URL in NIP-11 (pairing_relay_url,
    # serialized by nip11.rs; validated ws/wss by config.rs at our rev). This is
    # the upstream-PREFERRED path: desktop obeys this string instead of deriving
    # <relay>/pair. ⚠ pairing_relay_url takes PRECEDENCE over the legacy derive,
    # so this MUST be THIS host's own /pair — a cross-wired/typo'd value silently
    # overrides the (working) legacy path and breaks pairing. Primary = buzzrelay.
    extraEnv.BUZZ_PAIRING_RELAY_URL = "wss://buzzrelay.orveth.dev/pair";
  };

  # ── Second buzz-relay instance: mobee-relay.orveth.dev (OPEN) ───────────────
  # A parallel buzz-relay unit on the same box, no shared state with the primary
  # (separate Postgres DB `buzz_open`, separate S3 bucket `buzz-open-relay-media`,
  # separate git-repo path, distinct BUZZ_RELAY_PRIVATE_KEY). Purpose: mobee
  # open market surface — anonymous ingest for arbitrary event kinds.
  #
  # Config knobs, all set via env below:
  #   BUZZ_REQUIRE_RELAY_MEMBERSHIP=false + BUZZ_REQUIRE_AUTH_TOKEN=false ⇒ open
  #   BUZZ_OPEN_INGEST=true ⇒ the ingest.rs catch-all maps unknown kinds to
  #       Scope::MessagesWrite instead of rejecting. Off on the primary relay.
  #   TYPESENSE_URL is intentionally UNSET ⇒ the relay falls back to Postgres
  #       FTS (search-service ready line in the logs); the open relay does NOT
  #       share the primary's Typesense index.
  #
  # Secrets file `/run/secrets/buzz-open-relay.env` must provide (0600):
  #   BUZZ_RELAY_PRIVATE_KEY=<64-hex, distinct from the primary>
  #   BUZZ_S3_ENDPOINT=https://s3.<region>.amazonaws.com
  #   BUZZ_S3_BUCKET=buzz-relay-media    # SHARED with the primary; content-
  #                                       # addressed (SHA-keyed) so collisions
  #                                       # between the two relays are
  #                                       # idempotent, not conflicts. Simpler
  #                                       # than provisioning a second bucket +
  #                                       # IAM policy.
  #   BUZZ_S3_ACCESS_KEY=<iam key>
  #   BUZZ_S3_SECRET_KEY=<iam secret>
  services.postgresql.ensureDatabases = [ "buzz_open" ];

  systemd.services.buzz-relay-open = {
    description = "Buzz relay (open ingest surface, mobee market)";
    after = [ "network-online.target" "postgresql.service" "redis-buzz-relay.service" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    # Same PATH bundle as the primary — the relay shells out to git, bash,
    # curl+openssl for the pre-receive hook (see the primary path list).
    path = [
      pkgs.git
      pkgs.postgresql
      pkgs.bash
      pkgs.curl
      pkgs.openssl.bin
    ];
    environment = {
      DATABASE_URL = "postgresql:///buzz_open?host=/run/postgresql&user=buzz";
      REDIS_URL = "redis://127.0.0.1:6379";              # shared with primary (pub/sub keys are event-id-namespaced)
      RELAY_URL = "wss://mobee-relay.orveth.dev";
      BUZZ_BIND_ADDR = "127.0.0.1:3001";
      BUZZ_HEALTH_PORT = "8081";
      BUZZ_METRICS_PORT = "9103";
      BUZZ_MEDIA_BASE_URL = "https://mobee-relay.orveth.dev/media";
      BUZZ_REQUIRE_AUTH_TOKEN = "false";
      BUZZ_REQUIRE_RELAY_MEMBERSHIP = "false";
      BUZZ_OPEN_INGEST = "true";
      # BUZZ_OPEN_READ (metadex 628bde29): pairs with OPEN_INGEST — /query
      # skips the membership gate for all kinds; ws REQ lets unauthed clients
      # run read-only historical queries against community-global rows;
      # channel-scoped REQs return bare EOSE; p-gated/engram/author-only stay
      # fail-closed; no anonymous live subscriptions.
      BUZZ_OPEN_READ = "true";
      BUZZ_AUTO_MIGRATE = "true";                        # fresh DB → let the relay apply 0001–0006
      BUZZ_GIT_CONFORMANCE_PROBE = "true";
      BUZZ_GIT_REPO_PATH = "/var/lib/buzz-open/repos";
      # Same #1770 kill switch as the primary: "" = push delivery disabled on
      # every rev; unset = block's APNs gateway on revs with #1770.
      BUZZ_PUSH_GATEWAY_DELIVERY_URL = "";
      RELAY_OWNER_PUBKEY = "981f1a1b8004db704ea05bc81122556ba10f9a8f5ccdb909bdd1b87734afda53";
      # Advertise the pairing sidecar in NIP-11 (upstream-preferred; overrides
      # the legacy derive). ⚠ MUST be THIS host's own /pair — mobee = mobee-relay,
      # NOT buzzrelay. A cross-wire here silently breaks working pairing.
      BUZZ_PAIRING_RELAY_URL = "wss://mobee-relay.orveth.dev/pair";
    };
    serviceConfig = {
      User = "buzz";
      Group = "buzz";
      EnvironmentFile = "/run/secrets/buzz-open-relay.env";
      ExecStart = "${buzz-relay-pkg}/bin/buzz-relay";
      Restart = "on-failure";
      RestartSec = "5s";
      StateDirectory = "buzz-open";
      LimitNOFILE = 65536;
    };
  };

  # ── Pairing sidecar: buzz-pair-relay on 127.0.0.1:5000 ──────────────────────
  # Fixes iOS<->desktop pairing (was `WebSocket connection failed: HTTP 404` on
  # <host>/pair). The main relay's router serves only "/"; the desktop's pairing
  # QR points at <host>/pair, which nothing answered. This ephemeral NIP-AB
  # pairing sidecar answers exactly that route. No DB, no auth, no persistence,
  # no history — bounded by design (128 conns / 4 KiB frames / 120 s TTL / 6
  # events per conn). Binds loopback only; Caddy adds TLS + the `/pair` path gate
  # (see the /pair handles on both vhosts below). Both hosts proxy to this one
  # host-agnostic sidecar.
  systemd.services.buzz-pair-relay = {
    description = "Buzz ephemeral pairing sidecar (NIP-AB, loopback)";
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];
    environment = {
      BUZZ_PAIR_RELAY_BIND_ADDR = "127.0.0.1:5000";
    };
    serviceConfig = {
      ExecStart = "${buzz-pair-relay-pkg}/bin/buzz-pair-relay";
      Restart = "on-failure";
      RestartSec = "5s";
      # No state, no secrets, no filesystem needs → lock it down hard.
      DynamicUser = true;
      # Loopback only; the sidecar never needs to reach out.
      RestrictAddressFamilies = [ "AF_INET" "AF_INET6" ];
      IPAddressAllow = [ "localhost" ];
      IPAddressDeny = "any";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      PrivateDevices = true;
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      RestrictNamespaces = true;
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      SystemCallArchitectures = "native";
      LimitNOFILE = 1024;
    };
  };

  # Route /pair -> the pairing sidecar on the PRIMARY vhost. The buzz module
  # generates buzzrelay.orveth.dev as a bare `reverse_proxy 127.0.0.1:3000`
  # (catches every path), so mkForce restructures it into an exact-match
  # `handle /pair` in front of the catch-all `handle` for the relay. Exact
  # `/pair` (no wildcard) mirrors nginx `location = /pair`. read_timeout 130s is
  # deliberately just above the sidecar's own 120 s TTL so the sidecar closes
  # first, not the proxy.
  services.caddy.virtualHosts."buzzrelay.orveth.dev".extraConfig = lib.mkForce ''
    handle /pair {
      reverse_proxy 127.0.0.1:5000 {
        transport http {
          read_timeout 130s
        }
      }
    }
    handle {
      reverse_proxy 127.0.0.1:3000
    }
  '';

  # Caddy vhost for the open relay. The primary relay's tls.enable already
  # brought Caddy up; we just add a second virtualHost. ACME issues a cert on
  # first request once mobee-relay.orveth.dev resolves to this box.
  services.caddy.virtualHosts."mobee-relay.orveth.dev" = {
    # `/network` = static observatory (MakePrisms/mobee web/network/dist/), rsync'd
    # to /var/lib/mobee-network/current out-of-band (caddy-owned so file_server can
    # read; /var/lib/buzz is 750:buzz and caddy can't traverse it). Flat files only,
    # no build step. Bare `/network` redirects to `/network/` so relative asset
    # paths resolve. Everything else falls through to the open relay on
    # 127.0.0.1:3001, so WS upgrades to wss://mobee-relay.orveth.dev/ still pass
    # through untouched.
    extraConfig = ''
      redir /network /network/ 308
      handle_path /network/* {
        root * /var/lib/mobee-network/current
        file_server
      }
      handle /pair {
        reverse_proxy 127.0.0.1:5000 {
          transport http {
            read_timeout 130s
          }
        }
      }
      handle {
        reverse_proxy 127.0.0.1:3001
      }
    '';
  };

  # ── /network auto-sync: pull MakePrisms/mobee dev every 5 min ───────────────
  # Read-only deploy key at /root/.ssh/mobee_readonly (out-of-band; pubkey pasted
  # into repo Settings → Deploy keys). Tracks the `dev` branch — the team's
  # integration branch where observatory work lands first (per keeper:hearth).
  # Compares `git ls-remote dev` sha against a state file and syncs
  # `web/network/dist/` into /var/lib/mobee-network/current only when the sha
  # changes. Idempotent; safe to run when nothing's new.
  systemd.services.mobee-network-sync = {
    description = "Sync mobee network observatory dist/ from MakePrisms/mobee dev";
    path = [ pkgs.git pkgs.openssh pkgs.rsync pkgs.gawk pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      User = "root";
    };
    script = ''
      set -euo pipefail
      STATE_DIR=/var/lib/mobee-network
      CURRENT=$STATE_DIR/current
      SHA_FILE=$STATE_DIR/.deployed-sha
      KEY=/root/.ssh/mobee_readonly
      REPO=git@github.com:MakePrisms/mobee.git

      export GIT_SSH_COMMAND="ssh -i $KEY -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=/root/.ssh/known_hosts"

      REMOTE_SHA=$(git ls-remote "$REPO" dev | awk '{print $1}')
      if [ -z "$REMOTE_SHA" ]; then
        echo "failed to get remote sha" >&2
        exit 1
      fi

      LOCAL_SHA=""
      if [ -f "$SHA_FILE" ]; then
        LOCAL_SHA=$(cat "$SHA_FILE")
      fi

      if [ "$REMOTE_SHA" = "$LOCAL_SHA" ]; then
        echo "up to date at $REMOTE_SHA"
        exit 0
      fi

      echo "syncing $LOCAL_SHA -> $REMOTE_SHA"
      TMP=$(mktemp -d /tmp/mobee-sync.XXXXXX)
      trap 'rm -rf "$TMP"' EXIT
      git clone --depth 1 --filter=blob:none --sparse -b dev "$REPO" "$TMP/repo" >/dev/null
      cd "$TMP/repo"
      git sparse-checkout set web/network/dist
      FETCHED_SHA=$(git rev-parse HEAD)
      if [ ! -d web/network/dist ]; then
        echo "dist dir missing in repo at $FETCHED_SHA" >&2
        exit 1
      fi
      mkdir -p "$CURRENT"
      rsync -a --delete web/network/dist/ "$CURRENT/"
      chown -R caddy:caddy "$CURRENT"
      echo "$FETCHED_SHA" > "$SHA_FILE"
      echo "deployed $FETCHED_SHA"
    '';
  };

  systemd.timers.mobee-network-sync = {
    description = "Poll MakePrisms/mobee dev for observatory updates";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "2min";
      OnUnitActiveSec = "5min";
      Unit = "mobee-network-sync.service";
    };
  };

  # ── Daily Postgres backup -> the same S3 bucket ─────────────────────────────
  # Postgres (events) + S3 (media + git) are the only durable state, so a daily
  # pg_dump to S3 makes the box disposable. Restore on a fresh box with:
  #   aws s3 cp s3://<bucket>/pg-backups/buzz-<ts>.sql.gz - | gunzip | psql buzz
  # TEST a restore once before relying on it. Turn ON S3 bucket versioning too.
  systemd.services.buzz-pg-backup = {
    description = "Daily pg_dump of the buzz database to S3";
    serviceConfig = {
      Type = "oneshot";
      User = "postgres";
      EnvironmentFile = "/run/secrets/buzz-relay.env";  # provides BUZZ_S3_BUCKET + AWS creds
    };
    path = [ pkgs.postgresql pkgs.awscli2 pkgs.gzip ];
    script = ''
      set -euo pipefail
      ts=$(date -u +%Y%m%dT%H%M%SZ)
      pg_dump buzz | gzip | aws s3 cp - "s3://$BUZZ_S3_BUCKET/pg-backups/buzz-$ts.sql.gz"
    '';
  };
  systemd.timers.buzz-pg-backup = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnCalendar = "daily"; Persistent = true; };
  };

  # ── Standard AWS NixOS host bits ────────────────────────────────────────────
  networking.hostName = "buzz-relay";

  # Persist the 4G /swapfile added live during the 2026-07 OOM incident (a
  # memory-heavy on-box Rust build starved userspace on this 2-vCPU/3.8G box
  # with zero swap). The swapfile was created out-of-band
  # (fallocate -l 4G /swapfile; chmod 600; mkswap; swapon) and survives reboot
  # as a file, but WITHOUT this declaration the kernel never swaps it on again.
  #
  # Declared WITHOUT `size` on purpose: `size` makes NixOS own the file and run
  # mkswap on it, which would reformat the already-active swap. No-size emits
  # only a swapon unit for the pre-existing, pre-formatted /swapfile — the safe,
  # non-destructive way to adopt a live swapfile into the config.
  swapDevices = [ { device = "/swapfile"; } ];

  # Caddy is the only public surface (80 + 443; tls.enable opens those). Backing
  # services (relay on :3000 loopback, health :8080, metrics :9102, Postgres,
  # Redis, Typesense) all stay on 127.0.0.1 — never opened here.
  networking.firewall.allowedTCPPorts = [ 22 80 443 ];

  # Caddy uses Let's Encrypt prod by default. (Staging override removed after the
  # first deploy confirmed the ACME flow worked end-to-end.)

  # Docker/CNI veth interfaces clobber the EC2 metadata route via dhcpcd; deny
  # them so the instance keeps its metadata route (nixpkgs#109389).
  networking.dhcpcd.denyInterfaces = [ "veth*" ];

  # amazon-image.nix wires its own boot/network init; disable the legacy
  # amazon-init unit so it doesn't fight cloud-init / the declarative config.
  virtualisation.amazon-init.enable = false;

  # SSH: key-only, no passwords, restrict :22 to your admin CIDR in the AWS
  # security group (not here).
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      PermitRootLogin = "prohibit-password";
    };
  };
  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIA41CQnWh+eADDGvbOHf84gsR3mL7dIgQ6CujxzCqGg buzz-relay"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDDiTGQUBhV43Xm6mmYYitTgwJyp9SjLk4PxjG+8TBT4 orveth@buzz-relay"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEhElP7Cllo0s+7ICzLu6C+zMXzmJYAgMN66aTwJU/5V keeper-maxplayer-buzzrelay-deploy"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIE4hcnKKHtjXLb6SrBefyKGhMtPbDW0byT8Ekv32GI+A keeper-hearth-buzzrelay-deploy"
  ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # Keep the Nix store from growing without bound on a long-lived box.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  # Match the NixOS release you first deployed; do not bump casually.
  system.stateVersion = "24.11";

  # ── WHEN YOU GET A DOMAIN: switch to TLS (wss://) ───────────────────────────
  # The web UI needs a secure context (wss://), so add a domain to unlock it.
  # Replace the relay block above with the TLS variant below, then create a DNS
  # A/AAAA record for the domain -> Elastic IP, change the security group to open
  # 80 + 443 and CLOSE 3000, and redeploy. (Do the first cert against Let's
  # Encrypt STAGING to avoid burning the prod rate limit on a typo.)
  #
  #   services.buzz.relay = {
  #     enable   = true;
  #     relayUrl = "wss://relay.<DOMAIN>";        # MUST match tls.domain (NIP-42 binds to it)
  #     bindAddr = "127.0.0.1:3000";              # only the proxy reaches the relay now
  #     openFirewall = false;                     # tls.enable opens 80/443 instead of 3000
  #     tls = {
  #       enable    = true;
  #       domain    = "relay.<DOMAIN>";
  #       acmeEmail = "<you@example.com>";        # a real address; ACME fails otherwise
  #     };
  #     # ...everything else (provision*, S3 environmentFile, lockdown) unchanged...
  #   };
  #
  # And update the firewall to match the proxy:
  #   networking.firewall.allowedTCPPorts = [ 22 80 443 ];
}
