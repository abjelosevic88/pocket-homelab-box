# The Pocket Box: Pocket Core plus the Pocket apps, each as one hardened systemd service with its
# data in /var/lib/pocket-<slug>, listening on loopback behind Caddy (modules/proxy.nix), which serves
# every app at https://<slug>.<domain>. Apps register with Core on start using a registration key that
# is generated on the first boot, so no secret is ever baked into an image.
#
# The same module runs Pocket on your own NixOS (pocket.box.appliance = false, nixosModules.pocket):
# then the apps you list are yours (they always run, in your system, and change with your rebuilds),
# and every other app can be installed, updated and removed from Pocket Core, which keeps it in a Nix
# profile of its own (/nix/var/nix/profiles/pocket-apps/<slug>) that no rebuild touches.
{ config, lib, pkgs, ... }:

let
  cfg = config.pocket.box;
  catalog = import ../apps.nix { inherit lib; };
  # Apps in the system (Pocket Core always): every app the box carries, or the apps you declared.
  enabled = lib.filterAttrs (slug: _: slug == "core" || lib.elem slug cfg.apps) catalog;
  apps = lib.filterAttrs (slug: _: slug != "core") enabled;
  # Apps that need services of the system beside them (Jellyfin, Immich, OnlyOffice…, modules/
  # services.nix): only a rebuild can set those up, so on your own NixOS they must be declared.
  wired = {
    watch = "Jellyfin and the download services";
    subtitles = "Jellyfin and Bazarr";
    requests = "Jellyfin, Navidrome and the download services";
    music = "Navidrome";
    radio = "Navidrome";
    photos = "its photo library setup (and Immich, if you use it)";
    office = "OnlyOffice";
    search = "SearXNG";
    lookout = "a headless Chromium";
    remote = "guacd";
  };
  # On your own NixOS: the apps Pocket Core installs, each from its own Nix profile.
  coreApps = lib.filterAttrs (slug: _: slug != "core" && !(apps ? ${slug}) && !(wired ? ${slug}))
    (if !cfg.appliance && cfg.installFromCore then catalog else { });
  # Every app with a unit: in the system, or installable from Core.
  units = enabled // coreApps;
  profilesDir = "/nix/var/nix/profiles/pocket-apps";

  url = import ./urls.nix cfg;
  publicUrl = slug: url.site slug;
  localUrl = app: "http://127.0.0.1:${toString app.port}";
  secretsFile = "/var/lib/pocket-box/secrets.env";
  # Install and Remove (modules/installer.py): an app runs only while its marker exists.
  appMarkers = "/var/lib/pocket-box/apps";
  installerEnv = "/var/lib/pocket-box/installer.env";
  installerSocket = "/run/pocket-box-installer/installer.sock";
  installerConfig = pkgs.writeText "pocket-box-installer.json" (builtins.toJSON {
    mode = if cfg.appliance then "box" else "nixos";
    socket = installerSocket;
    markers = appMarkers;
    data_root = "/var/lib";
    token_file = installerEnv;
    name_file = "/var/lib/pocket-box-name/domain";
    inherit (cfg) domain;
    platform = pkgs.stdenv.hostPlatform.system;
    catalog_url = "https://github.com/abjelosevic88/pocket-homelab-core/releases/download/catalog/apps.json";
    tools.systemctl = "${pkgs.systemd}/bin/systemctl";
    tools.journalctl = "${pkgs.systemd}/bin/journalctl"; # Core → an app → Logs
    # Every app of this release, carried or not (a Lite box downloads the rest on Install).
    # system: in this system (the box's apps, or the ones you declared); core: installed from Core
    # into its profile; wired: what it needs that only a rebuild sets up.
    # On the box the carried apps come from release.json instead, so this file (and the installer)
    # stays the same while pocket-box-apply switches a Lite box to more apps.
    apps = lib.mapAttrs (slug: app: {
      inherit (app) title port pname;
      version = if apps ? ${slug} then cfg.packages.${slug}.version else app.version;
      core = coreApps ? ${slug};
    } // lib.optionalAttrs (!cfg.appliance) { system = apps ? ${slug}; }
      // lib.optionalAttrs (wired ? ${slug}) { wired = wired.${slug}; })
      (lib.filterAttrs (slug: _: slug != "core") catalog);
    # Per-app updates and Core's installs: a Nix profile per app, built from the release flake.
    profiles = profilesDir;
    nix = "${config.nix.package}/bin/nix";
    updates_flake = cfg.appUpdates.flake;
    # The release this system was built from: what a Core-installed app is at least (never older).
    pinned_flake = cfg.appUpdates.pinnedFlake;
    release_file = cfg.appUpdates.releaseFile;
    pinned_paths = lib.mapAttrs (_: toString) cfg.appUpdates.pinnedPaths;
    backups = "/var/lib/pocket-box/update-backups";
    selection = "/var/lib/pocket-box/apps.json";
    release = "/run/current-system/etc/pocket-box/release.json";
    apply_unit = "pocket-box-apply.service";
    apply_log = "/var/lib/pocket-box/update/apply.log";
    apply_status = "/var/lib/pocket-box/update/apply.json";
  });
  screenConfig = pkgs.writeText "pocket-box-screen.json" (builtins.toJSON {
    out = "/run/pocket-box-screen/screen.issue";
    name_file = "/var/lib/pocket-box-name/domain";
    choice_file = "/var/lib/pocket-box-name/choice.json";
    password_flag = "/var/lib/pocket-box/agent/password-set";
    apply_status = "/var/lib/pocket-box/update/apply.json";
    inherit (url) landing;
    qrencode = "${pkgs.qrencode}/bin/qrencode";
    agetty = "${pkgs.util-linux}/bin/agetty";
  });
  screen = pkgs.writers.writePython3 "pocket-box-screen" { flakeIgnore = [ "E501" ]; } (builtins.readFile ./screen.py);
  installer = pkgs.writers.writePython3 "pocket-box-installer" { flakeIgnore = [ "E501" ]; } (builtins.readFile ./installer.py);

  mediaDir = "/srv/media";
  # Caddy's own CA (proxy mode "internal"), which the apps must trust to reach each other.
  caUnit = lib.optional (cfg.proxy.mode == "internal") "pocket-box-ca.service";

  # In front of every app: once the box has its public name (modules/names.nix), the app's public URLs
  # use it instead of <domain>. Without the name it changes nothing.
  envWrap = pkgs.writeShellScript "pocket-box-env" ''
    name=$(cat /var/lib/pocket-box-name/domain 2>/dev/null || true)
    if [ -n "$name" ]; then
      # env -0, not compgen: the system's bash is built without programmable completion.
      while IFS= read -r -d "" kv; do
        k=''${kv%%=*}
        v=''${kv#*=}
        case "$v" in
          *.${cfg.domain}*|*//${cfg.domain}*)
            v=''${v//.${cfg.domain}/.$name}
            v=''${v//\/\/${cfg.domain}/\/\/$name}
            export "$k=$v" ;;
        esac
      done < <(env -0)
    fi
    exec "$@"
  '';

  # Starts an app from the newer of its build in this system and its own profile (a per-app update
  # from Core, or an app Core installed). An equal version runs from the system.
  launcher = slug: app:
    let
      pkg = if apps ? ${slug} || slug == "core" then cfg.packages.${slug} else null;
      coreutils = "${pkgs.coreutils}/bin";
    in
    pkgs.writeShellScript "pocket-${slug}-start" ''
      bin=${if pkg != null then lib.escapeShellArg (lib.getExe pkg) else "''"}
      have=${lib.escapeShellArg (if pkg != null then pkg.version else "")}
      p=${profilesDir}/${slug}
      if [ -x "$p/bin/${app.pname}" ]; then
        name=$(${coreutils}/basename "$(${coreutils}/readlink -f "$p")")
        v=''${name:33}
        v=''${v#${app.pname}-}
        if [ -z "$bin" ] || [ "$(printf '%s\n%s\n' "$have" "$v" | ${coreutils}/sort -V | ${coreutils}/tail -n1)" != "$have" ]; then
          bin=$p/bin/${app.pname}
        fi
      fi
      if [ -z "$bin" ]; then
        echo "${app.title} is not downloaded yet: install it from Pocket Core" >&2
        exit 1
      fi
      exec ${envWrap} "$bin"
    '';

  common = slug: app:
    let
      root = app.root or false;
      caps = app.capabilities or [ ];
      media = app.media or null;
    in
    {
      description = app.title;
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" "pocket-box-secrets.service" "pocket-box-apps.service" ] ++ caUnit;
      wants = [ "network-online.target" "pocket-box-apps.service" ] ++ caUnit;
      # Installed (Core → Apps → Install an app) or not: see modules/installer.py. Core always runs,
      # and so do the apps you declared on your own NixOS.
      unitConfig = lib.optionalAttrs (slug != "core" && (cfg.appliance || !(apps ? ${slug}))) { ConditionPathExists = "${appMarkers}/${slug}"; };
      requires = [ "pocket-box-secrets.service" ];
      environment = {
        DATA_DIR = "/var/lib/pocket-${slug}";
        HOME = "/var/lib/pocket-${slug}";
        HOST = "127.0.0.1";
        PORT = toString app.port;
        BASE_URL = publicUrl slug;
        SECURE_COOKIES = "true";
        # The system CAs plus the box's own, so apps can reach each other (and Core's OIDC) over https.
        SSL_CERT_FILE = url.caBundle;
        LOG_LEVEL = "info";
      } // lib.optionalAttrs (config.time.timeZone != null) {
        # Otherwise the apps follow /etc/localtime, which the setup wizard sets.
        TZ = config.time.timeZone;
      } // (app.environment or { });
      serviceConfig = {
        ExecStart = launcher slug app;
        EnvironmentFile = [ secretsFile ];
        DynamicUser = !root;
        StateDirectory = "pocket-${slug}";
        StateDirectoryMode = "0750";
        WorkingDirectory = "/var/lib/pocket-${slug}";
        Restart = "on-failure";
        RestartSec = 3;
        NoNewPrivileges = true;
        # Apps that run as root (Backups, Database) need the disks and the other apps' data.
        ProtectSystem = if root then "full" else "strict";
        ProtectHome = !root;
        PrivateDevices = !root;
        PrivateTmp = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        RestrictAddressFamilies = [ "AF_INET" "AF_INET6" "AF_UNIX" "AF_NETLINK" ]
          ++ lib.optional (lib.elem "CAP_NET_RAW" caps) "AF_PACKET";
      } // lib.optionalAttrs (caps != [ ]) {
        AmbientCapabilities = caps;
        CapabilityBoundingSet = caps;
      } // lib.optionalAttrs (media != null) {
        SupplementaryGroups = [ "pocket-media" ];
        UMask = "0002";
      } // lib.optionalAttrs (media == "rw") {
        ReadWritePaths = [ mediaDir ];
      };
    };
in
{
  imports = [ ./services.nix ./proxy.nix ./system.nix ./updates.nix ./names.nix ];

  options.pocket.box = {
    enable = lib.mkEnableOption "the Pocket Box (Pocket Core and the Pocket apps)";

    appliance = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        The whole Pocket Box appliance: the box's screen, its agent for the setup wizard (time zone,
        Wi-Fi, Tailscale, console password), Pocket's free names and nightly updates of the whole
        system. Off for Pocket on your own NixOS (nixosModules.pocket): then only Pocket Core, the
        apps, the services they need and the installer, and nothing of your system is changed.
      '';
    };

    installFromCore = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        On your own NixOS: Pocket Core can install, update and remove every app you didn't declare in
        pocket.box.apps (except the few that need services only a rebuild sets up). Each lives in its
        own Nix profile, /nix/var/nix/profiles/pocket-apps/<slug>, which no rebuild changes.
      '';
    };

    appUpdates = {
      flake = lib.mkOption {
        type = lib.types.str;
        default = "github:abjelosevic88/pocket-homelab-box/stable";
        description = "Where Pocket Core's per-app updates (and its installs on your own NixOS) come from.";
      };
      pinnedFlake = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          The release this system was built from (set by nixosModules.pocket). An app Pocket Core
          installed is never older than this release's: a rebuild after `nix flake update` moves it
          up, and never down.
        '';
      };
      pinnedPaths = lib.mkOption {
        type = lib.types.attrsOf lib.types.raw;
        default = { };
        internal = true;
        description = "For tests: slug → the app's build of this system's release, standing in for pinnedFlake.";
      };
      releaseFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        internal = true;
        description = "For tests: a JSON file {slug: {version, path}} standing in for the release flake.";
      };
    };

    packages = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = pkgs.pocket;
      defaultText = lib.literalExpression "pkgs.pocket";
      internal = true;
      description = "The app packages: the overlay's on the box, the release's own (prebuilt in its cache) on your own NixOS.";
    };

    units = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      readOnly = true;
      internal = true;
      description = "Every app with a service (pocket-<slug>): in the system, or installable from Pocket Core.";
    };

    domain = lib.mkOption {
      type = lib.types.str;
      default = "${config.networking.hostName}.local";
      defaultText = lib.literalExpression ''"''${config.networking.hostName}.local"'';
      description = ''
        The box's own name. Every app is served at https://<slug>.<domain>, the bare domain is the
        landing page. Names under .local are announced over mDNS.
      '';
    };

    httpsPort = lib.mkOption {
      type = lib.types.port;
      default = 443;
      description = "Port Caddy serves https on. Anything but 443 ends up in every URL.";
    };

    httpPort = lib.mkOption {
      type = lib.types.port;
      default = 80;
      description = "Port of the plain-http landing page (certificate download) and the https redirects.";
    };

    apps = lib.mkOption {
      type = lib.types.listOf (lib.types.enum (lib.attrNames catalog));
      default = if cfg.appliance then lib.attrNames catalog else [ ];
      defaultText = lib.literalExpression "every app on the box; none on your own NixOS";
      description = ''
        Which Pocket apps are in the system. Core always runs. On the box these are the apps it carries
        (Install and Remove switch them on and off). On your own NixOS these are yours: they always
        run, change with your rebuilds, and Pocket Core leaves them alone.
      '';
    };

    appOptions = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
      example = { photos = { driver = "native"; immich = false; }; };
      description = ''
        The per-app choices kept in /var/lib/pocket-box/apps.json under "options" (passed in by the
        flake's lib.boxSystem). Each app's own options read their defaults from here, e.g.
        pocket.box.photos.driver from options.photos.driver.
      '';
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [ {
    pocket.box.units = lib.attrNames units;

    # Only Core's group opens the installer's (and the box agent's) socket.
    users.groups.pocket-box-agent = { };
    systemd.tmpfiles.settings."10-pocket-apps-profiles".${profilesDir}.d = { mode = "0755"; user = "root"; group = "root"; };

    systemd.services = lib.mkMerge [
      {
        # One registration key per box, made on the first boot and shared by Core and the apps.
        pocket-box-secrets = {
          description = "Pocket Box first-boot secrets";
          wantedBy = [ "multi-user.target" ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            StateDirectory = "pocket-box";
            StateDirectoryMode = "0700";
            UMask = "0077";
          };
          path = [ pkgs.coreutils ];
          script = ''
            f=${secretsFile}
            if [ ! -s "$f" ]; then
              key="pcreg_$(head -c 24 /dev/urandom | base32 | tr -d '=' | tr 'A-Z' 'a-z')"
              printf 'REGISTRATION_KEY=%s\nCORE_REGISTRATION_KEY=%s\n' "$key" "$key" > "$f.tmp"
              mv "$f.tmp" "$f"
            fi
            # Core's key to the app installer (only Core reads this file; the apps never see it).
            i=${installerEnv}
            if [ ! -s "$i" ]; then
              printf 'INSTALLER_TOKEN=pinst_%s\n' "$(head -c 24 /dev/urandom | base32 | tr -d '=' | tr 'A-Z' 'a-z')" > "$i.tmp"
              mv "$i.tmp" "$i"
            fi
          '';
        };

        pocket-core.environment.OIDC_ISSUER = publicUrl "core";

        # Which apps are installed. On the first boot (a new box, or one updating to the release that
        # brought Install and Remove) every app the box carries is; apps that arrive later with an
        # update start out not installed, ready in Core → Apps → Install an app.
        pocket-box-apps = {
          description = "Pocket Box installed apps";
          wantedBy = [ "multi-user.target" ];
          serviceConfig = { Type = "oneshot"; RemainAfterExit = true; StateDirectory = "pocket-box"; StateDirectoryMode = "0700"; };
          path = [ pkgs.coreutils pkgs.jq ];
          # A box that chose its apps (pocket-install --bundle/--apps, Lite) starts with just those;
          # the ones it doesn't carry yet come with pocket-box-apply.
          # On your own NixOS nothing is seeded: your declared apps always run, the rest Core installs.
          script = lib.optionalString cfg.appliance ''
            d=${appMarkers}
            sel=/var/lib/pocket-box/apps.json
            if [ ! -e "$d/.seeded" ]; then
              mkdir -p "$d"
              carried=" ${lib.concatStringsSep " " (lib.attrNames apps)} "
              # apps.json may carry only options (every app, but a choice made for one of them).
              if [ -s "$sel" ] && jq -e '.apps | type == "array"' "$sel" >/dev/null; then wanted=$(jq -r '.apps[]' "$sel"); else wanted=$carried; fi
              for a in $wanted; do
                case "$carried" in *" $a "*) touch "$d/$a" ;; esac
              done
              touch "$d/.seeded"
            fi
          '';
        };

      }

      (lib.mkIf cfg.appliance {
        pocket-box-screen = {
          description = "Pocket Box screen (address and console login)";
          wantedBy = [ "multi-user.target" ];
          before = [ "getty@tty1.service" "serial-getty@ttyS0.service" ];
          serviceConfig = { Type = "oneshot"; ExecStart = "${screen} ${screenConfig}"; RuntimeDirectory = "pocket-box-screen"; RuntimeDirectoryPreserve = "yes"; };
        };
      })

      {

        pocket-box-installer = {
          description = "Pocket Box app installer (Install and Remove for Pocket Core)";
          wantedBy = [ "multi-user.target" ];
          # Not after the network: Core waits for this, and the newest releases are read in the background.
          after = [ "pocket-box-secrets.service" "pocket-box-apps.service" ];
          requires = [ "pocket-box-secrets.service" ];
          wants = [ "pocket-box-apps.service" ];
          before = [ "pocket-core.service" ];
          # nix builds the apps' profiles; git for github: flakes.
          path = [ config.nix.package pkgs.git pkgs.coreutils ];
          serviceConfig = {
            ExecStart = "${installer} ${installerConfig}";
            RuntimeDirectory = "pocket-box-installer";
            RuntimeDirectoryMode = "0750";
            Group = "pocket-box-agent";
            UMask = "0007";
            Restart = "on-failure";
            RestartSec = 3;
          };
        };

        pocket-core = {
          wants = [ "pocket-box-installer.service" ];
          after = [ "pocket-box-installer.service" ];
          environment.INSTALLER_SOCKET = installerSocket;
          serviceConfig.EnvironmentFile = [ installerEnv ];
          serviceConfig.SupplementaryGroups = [ "pocket-box-agent" ];
        };
      }

      (lib.mapAttrs' (slug: app: lib.nameValuePair "pocket-${slug}" (common slug app)) units)

      (lib.mapAttrs' (slug: app: lib.nameValuePair "pocket-${slug}" {
        after = [ "pocket-core.service" ];
        wants = [ "pocket-core.service" ];
        environment = {
          CORE_URL = localUrl catalog.core;
          CORE_APP_URL = localUrl app;
        };
      }) (lib.filterAttrs (slug: _: slug != "core") units))
    ];

    # Shared media (films, series, music, books, audiobooks, games) for the apps and services that use it.
    users.groups.pocket-media = { };
    systemd.tmpfiles.settings."10-pocket-media" = lib.genAttrs
      ([ mediaDir ] ++ map (d: "${mediaDir}/${d}") [ "movies" "tv" "music" "books" "audiobooks" "games" ])
      (_: { d = { mode = "2775"; user = "root"; group = "pocket-media"; }; });

    # pocket.local on the LAN (the per-app names are announced by modules/proxy.nix).
    services.avahi = lib.mkIf cfg.appliance {
      enable = true;
      nssmdns4 = true;
      settings.publish = {
        # nixpkgs turns all publishing off unless this is set explicitly.
        disable-publishing = false;
        publish-addresses = true;
        publish-workstation = true;
      };
    };

    # Caddy serves every app; the apps themselves only listen on loopback.
    pocket.box.sites = lib.mapAttrs (_: app: app.port) units;
  }

  (lib.mkIf cfg.appliance {
    # The box's screen: the address (with a QR code) and how the console login works, kept current by
    # pocket-box-screen (modules/screen.py). The help line is what shows if that ever fails.
    services.getty.helpLine = ''

      Pocket Box: open ${url.landing} on a phone or laptop on the same network.
    '';
    environment.etc."issue.d/pocket-box.issue".source = "/run/pocket-box-screen/screen.issue";
    # Again when the box gets its name or a console password, and every few minutes besides.
    systemd.paths.pocket-box-screen = {
      wantedBy = [ "multi-user.target" ];
      pathConfig = {
        PathChanged = [ "/var/lib/pocket-box-name/domain" "/var/lib/pocket-box-name/choice.json" "/var/lib/pocket-box/agent/password-set" ];
        Unit = "pocket-box-screen.service";
      };
    };
    systemd.timers.pocket-box-screen = {
      wantedBy = [ "timers.target" ];
      timerConfig = { OnBootSec = "1min"; OnUnitActiveSec = "5min"; };
    };
  }) ]);
}
