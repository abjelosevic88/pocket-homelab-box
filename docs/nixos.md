# Pocket on your own NixOS

The Pocket Box is a whole NixOS system. If you already run NixOS with flakes, you can add Pocket to
your own system instead: `nixosModules.pocket` brings Pocket Core, the apps and the services they
need, and changes nothing else (no network, users, time zone, boot loader or system updates of its
own).

## Setup

```nix
# flake.nix
{
  inputs.pocket.url = "github:abjelosevic88/pocket-homelab-box/stable";

  outputs = { nixpkgs, pocket, ... }: {
    nixosConfigurations.myhost = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      modules = [ ./configuration.nix pocket.nixosModules.pocket ];
    };
  };
}
```

```nix
# configuration.nix
services.pocket = {
  enable = true;
  domain = "pocket.example.org";        # apps at https://<app>.pocket.example.org
  proxy.email = "you@example.org";      # for Let's Encrypt
  apps = [ ];                            # apps that are yours (see below); [ ] = Core decides
};
```

Every app comes prebuilt from Pocket's binary cache, which the module adds to `nix.settings`. That
setting only takes effect after the first rebuild, so pass it for that one:

```sh
sudo nixos-rebuild switch --flake .#myhost \
  --option extra-substituters https://pocket-box.cachix.org \
  --option extra-trusted-public-keys pocket-box.cachix.org-1:O8P8jwbI2OVtlC75SN+sbw3yBU18W3KWIqdgfoGpLYo=
```

Then open `https://core.<domain>`. Only x86_64-linux is built and cached.

The first person to open Pocket Core on a new install becomes its owner. On a machine the internet
can reach, either open it right after the first rebuild, or give Core its owner up front (an
environment file outside the Nix store, e.g. from sops-nix or agenix):

```nix
# /run/secrets/pocket-core.env: ADMIN_EMAIL=you@example.org and ADMIN_PASSWORD=…
systemd.services.pocket-core.serviceConfig.EnvironmentFile = [ "/run/secrets/pocket-core.env" ];
```

## Who owns which app

| | Apps in `services.pocket.apps` | Every other app |
|---|---|---|
| Installed by | your configuration | Pocket Core → Apps → Install an app |
| Lives in | your system | its own Nix profile, `/nix/var/nix/profiles/pocket-apps/<slug>` |
| Updated by | `nix flake update pocket` + rebuild | Update in Pocket Core (or Core's automatic updates) |
| Removed by | taking it out of the list + rebuild | Remove in Pocket Core |
| In Pocket Core | "In your NixOS config": no Update or Remove | like on any Pocket server |

A rebuild never undoes what Pocket Core did: the profiles and the list of installed apps
(`/var/lib/pocket-box/apps/`) are outside your system. Rebuilds only move Core's apps **up**: when your
flake's Pocket release has a newer version of an app Core installed, the app moves to it after the
rebuild. It never moves down, so an app Core updated past your release stays where it is.

A few apps need services of the system beside them, which only a rebuild can set up. List these in
`services.pocket.apps` (Pocket Core shows them as "Add in NixOS"):

| App | Needs |
|---|---|
| watch, requests, subtitles | Jellyfin, Radarr/Sonarr/Prowlarr/SABnzbd, Bazarr |
| music, radio | Navidrome |
| photos | its library setup (`services.pocket.photos.driver`), Immich if you use it |
| office | OnlyOffice |
| search | SearXNG |
| lookout | a headless Chromium |
| remote | guacd |

Each app's data is in `/var/lib/pocket-<slug>` and stays there when the app is removed, whoever
removed it. Installing it again brings everything back. Moving an app between the two kinds keeps
its data too.

## Updates

Pocket Core's **Update** downloads the app's newest release (from
`services.pocket.appUpdates.flake`, the `stable` branch by default) into its profile while the app
keeps running. Then it stops the app, copies its data to `/var/lib/pocket-box/update-backups/<slug>`
(the last two are kept), starts the new version and waits for it to answer. If it doesn't, the
earlier version and its data go back.

A Pocket app's profile is an ordinary Nix profile: `ls -l /nix/var/nix/profiles/pocket-apps/` shows
each app's generations, and `nix-collect-garbage -d` keeps the current one.

## The front door

`services.pocket.proxy.mode`:

- **`acme`** (the default here): Caddy serves `https://<app>.<domain>` with Let's Encrypt
  certificates. Point `*.<domain>` and `<domain>` at the machine and open ports 80 and 443.
  Certificates are fetched on demand, only for Pocket's own names and only once one is visited, so
  the ~95 app names don't hit Let's Encrypt's weekly limit.
- **`internal`**: Caddy with its own certificate authority, as on the Pocket Box. Every device
  has to trust it once (`/var/lib/pocket-box-ca/pocket-box-ca.crt`).
- **`none`**: no proxy. Serve each entry of `config.pocket.box.sites` (name → loopback port) as
  `https://<name>.<domain>` yourself, for example with nginx:

  ```nix
  services.nginx.virtualHosts = lib.mapAttrs' (name: port: lib.nameValuePair "${name}.pocket.example.org" {
    enableACME = true;
    forceSSL = true;
    locations."/" = { proxyPass = "http://127.0.0.1:${toString port}"; proxyWebsockets = true; };
  }) config.pocket.box.sites;
  ```

## Options

`services.pocket` is the same as `pocket.box`. The ones that matter here:

| Option | Default | |
|---|---|---|
| `enable` | `false` | |
| `domain` | `<hostName>.local` | |
| `apps` | `[ ]` | apps that are yours |
| `installFromCore` | `true` | `false`: Pocket Core installs nothing; only your apps run |
| `appUpdates.flake` | `github:abjelosevic88/pocket-homelab-box/stable` | where Update looks |
| `proxy.mode` | `acme` | `acme`, `internal` or `none` |
| `proxy.email` | `null` | Let's Encrypt's contact address |
| `httpsPort`, `httpPort` | 443, 80 | |
| `jellyfin.enable`, `immich.enable`, … | follow `apps` | the services beside the apps |

`appliance` (`false` here) and `updates.enable` (off here) belong to the Pocket Box itself: they would
manage the machine's network and users and switch the whole system to the box's, so leave them off.

The VM test `nix build -L .#checks.x86_64-linux.nixos-module` covers Core's install, a rebuild
moving an app up, Update, a failed update going back, a rebuild that keeps Core's apps and Remove.
