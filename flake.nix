{
  description = "Pocket Box: a NixOS appliance with Pocket Core and the Pocket apps";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # App sources, pinned in flake.lock. Each has its own entry in apps.nix.
    pocket-core = { url = "github:abjelosevic88/pocket-homelab-core/v0.69.2"; flake = false; };
    pocket-ai = { url = "github:abjelosevic88/pocket-homelab-ai/v0.161.24"; flake = false; };
    pocket-alerts = { url = "github:abjelosevic88/pocket-homelab-alerts/v0.5.5"; flake = false; };
    pocket-audiobooks = { url = "github:abjelosevic88/pocket-homelab-audiobooks/v1.9.3"; flake = false; };
    pocket-backups = { url = "github:abjelosevic88/pocket-homelab-backups/v0.7.2"; flake = false; };
    pocket-blog = { url = "github:abjelosevic88/pocket-homelab-blog/v0.2.3"; flake = false; };
    pocket-blueprint = { url = "github:abjelosevic88/pocket-homelab-blueprint/v0.3.3"; flake = false; };
    pocket-boards = { url = "github:abjelosevic88/pocket-homelab-boards/v0.2.3"; flake = false; };
    pocket-booking = { url = "github:abjelosevic88/pocket-homelab-booking/v0.2.3"; flake = false; };
    pocket-bookshelf = { url = "github:abjelosevic88/pocket-homelab-bookshelf/v0.27.2"; flake = false; };
    pocket-calendar = { url = "github:abjelosevic88/pocket-homelab-calendar/v0.11.2"; flake = false; };
    pocket-cameras = { url = "github:abjelosevic88/pocket-homelab-cameras/v0.6.0"; flake = false; };
    pocket-capsule = { url = "github:abjelosevic88/pocket-homelab-capsule/v0.2.4"; flake = false; };
    pocket-chat = { url = "github:abjelosevic88/pocket-homelab-chat/v0.3.3"; flake = false; };
    pocket-clips = { url = "github:abjelosevic88/pocket-homelab-clips/v0.5.3"; flake = false; };
    pocket-contacts = { url = "github:abjelosevic88/pocket-homelab-contacts/v1.1.3"; flake = false; };
    pocket-crm = { url = "github:abjelosevic88/pocket-homelab-crm/v0.3.3"; flake = false; };
    pocket-database = { url = "github:abjelosevic88/pocket-homelab-database/v0.2.3"; flake = false; };
    pocket-day = { url = "github:abjelosevic88/pocket-homelab-day/v0.54.2"; flake = false; };
    pocket-devices = { url = "github:abjelosevic88/pocket-homelab-devices/v0.13.1"; flake = false; };
    pocket-documents = { url = "github:abjelosevic88/pocket-homelab-documents/v0.12.4"; flake = false; };
    pocket-draw = { url = "github:abjelosevic88/pocket-homelab-draw/v0.5.3"; flake = false; };
    pocket-errors = { url = "github:abjelosevic88/pocket-homelab-errors/v0.5.3"; flake = false; };
    pocket-family = { url = "github:abjelosevic88/pocket-homelab-family/v0.2.3"; flake = false; };
    pocket-files = { url = "github:abjelosevic88/pocket-homelab-files/v0.19.1"; flake = false; };
    pocket-fitness = { url = "github:abjelosevic88/pocket-homelab-fitness/v0.2.3"; flake = false; };
    pocket-flows = { url = "github:abjelosevic88/pocket-homelab-flows/v0.14.3"; flake = false; };
    pocket-forms = { url = "github:abjelosevic88/pocket-homelab-forms/v0.3.3"; flake = false; };
    pocket-forum = { url = "github:abjelosevic88/pocket-homelab-forum/v0.2.4"; flake = false; };
    pocket-gamebuilder = { url = "github:abjelosevic88/pocket-homelab-game-builder/v0.2.4"; flake = false; };
    pocket-games = { url = "github:abjelosevic88/pocket-homelab-games/v0.4.3"; flake = false; };
    pocket-garage = { url = "github:abjelosevic88/pocket-homelab-garage/v0.15.3"; flake = false; };
    pocket-guitar = { url = "github:abjelosevic88/pocket-homelab-guitar/v0.9.0"; flake = false; };
    pocket-habits = { url = "github:abjelosevic88/pocket-homelab-habit-tracker/v0.7.3"; flake = false; };
    pocket-health = { url = "github:abjelosevic88/pocket-homelab-health/v0.9.3"; flake = false; };
    pocket-home = { url = "github:abjelosevic88/pocket-homelab-home/v0.7.3"; flake = false; };
    pocket-horoscope = { url = "github:abjelosevic88/pocket-homelab-horoscope/v0.5.3"; flake = false; };
    pocket-hub = { url = "github:abjelosevic88/pocket-homelab-hub/v0.12.1"; flake = false; };
    pocket-inventory = { url = "github:abjelosevic88/pocket-homelab-inventory/v0.8.3"; flake = false; };
    pocket-invoicing = { url = "github:abjelosevic88/pocket-homelab-invoicing/v0.19.0"; flake = false; };
    pocket-jam = { url = "github:abjelosevic88/pocket-homelab-jam/v0.9.3"; flake = false; };
    pocket-jobs = { url = "github:abjelosevic88/pocket-homelab-jobs/v0.2.3"; flake = false; };
    pocket-karaoke = { url = "github:abjelosevic88/pocket-homelab-karaoke/v0.2.4"; flake = false; };
    pocket-kitchen = { url = "github:abjelosevic88/pocket-homelab-kitchen/v0.7.3"; flake = false; };
    pocket-league = { url = "github:abjelosevic88/pocket-homelab-league/v0.5.3"; flake = false; };
    pocket-learn = { url = "github:abjelosevic88/pocket-homelab-learn/v0.3.3"; flake = false; };
    pocket-library = { url = "github:abjelosevic88/pocket-homelab-library/v0.14.3"; flake = false; };
    pocket-lookout = { url = "github:abjelosevic88/pocket-homelab-lookout/v0.4.8"; flake = false; };
    pocket-mail = { url = "github:abjelosevic88/pocket-homelab-email/v0.6.3"; flake = false; };
    pocket-map = { url = "github:abjelosevic88/pocket-homelab-map/v0.3.3"; flake = false; };
    pocket-math = { url = "github:abjelosevic88/pocket-homelab-math/v0.3.4"; flake = false; };
    pocket-money = { url = "github:abjelosevic88/pocket-homelab-money/v0.29.3"; flake = false; };
    pocket-monitoring = { url = "github:abjelosevic88/pocket-homelab-monitoring/v0.9.3"; flake = false; };
    pocket-move = { url = "github:abjelosevic88/pocket-homelab-move/v0.1.12"; flake = false; };
    pocket-movement = { url = "github:abjelosevic88/pcket-homelab-movent/v0.6.4"; flake = false; };
    pocket-music = { url = "github:abjelosevic88/pocket-homelab-music/v0.13.0"; flake = false; };
    pocket-network = { url = "github:abjelosevic88/pocket-homelab-network/v0.2.3"; flake = false; };
    pocket-notes = { url = "github:abjelosevic88/pocket-homelab-notes/v0.20.4"; flake = false; };
    pocket-nutrition = { url = "github:abjelosevic88/pocket-homelab-nutrition/v0.4.3"; flake = false; };
    pocket-office = { url = "github:abjelosevic88/pocket-homelab-office/v0.9.3"; flake = false; };
    pocket-parcels = { url = "github:abjelosevic88/pocket-homelab-parcels/v0.7.1"; flake = false; };
    pocket-pets = { url = "github:abjelosevic88/pocket-homelab-pets/v0.4.3"; flake = false; };
    pocket-photolab = { url = "github:abjelosevic88/pocket-homelab-photo-lab/v0.4.2"; flake = false; };
    pocket-photos = { url = "github:abjelosevic88/pocket-homelab-photos/v0.29.2"; flake = false; };
    pocket-places = { url = "github:abjelosevic88/pocket-homelab-places/v0.5.1"; flake = false; };
    pocket-podcasts = { url = "github:abjelosevic88/pocket-homelab-podcasts/v0.7.3"; flake = false; };
    pocket-pr-review = { url = "github:abjelosevic88/pocket-homelab-pr-review/v0.12.2"; flake = false; };
    pocket-printfarm = { url = "github:abjelosevic88/pocket-homelab-print-farm/v0.4.4"; flake = false; };
    pocket-projects = { url = "github:abjelosevic88/pocket-homelab-projects/v0.79.2"; flake = false; };
    pocket-puzzlecraft = { url = "github:abjelosevic88/pocket-homelab-puzzlecraft/v0.3.4"; flake = false; };
    pocket-quest = { url = "github:abjelosevic88/pocket-homelab-quest/v0.3.3"; flake = false; };
    pocket-radio = { url = "github:abjelosevic88/pocket-homelab-radio/v0.3.3"; flake = false; };
    pocket-reader = { url = "github:abjelosevic88/pocket-homelab-reader/v0.4.3"; flake = false; };
    pocket-remote = { url = "github:abjelosevic88/pocket-homelab-remote/v0.7.3"; flake = false; };
    pocket-renewals = { url = "github:abjelosevic88/pocket-homelab-renewals/v0.11.1"; flake = false; };
    pocket-rentals = { url = "github:abjelosevic88/pocket-homelab-rentals/v0.4.0"; flake = false; };
    pocket-requests = { url = "github:abjelosevic88/pocket-homelab-requests/v0.12.3"; flake = false; };
    pocket-review = { url = "github:abjelosevic88/pocket-homelab-review/v0.11.0"; flake = false; };
    pocket-rooms = { url = "github:abjelosevic88/pocket-homelab-rooms/v0.3.4"; flake = false; };
    pocket-search = { url = "github:abjelosevic88/pocket-homelab-search/v0.26.1"; flake = false; };
    pocket-sign = { url = "github:abjelosevic88/pocket-homelab-sign/v0.3.3"; flake = false; };
    pocket-sky = { url = "github:abjelosevic88/pocket-homelab-sky/v0.8.3"; flake = false; };
    pocket-slides = { url = "github:abjelosevic88/pocket-homelab-slides/v0.3.4"; flake = false; };
    pocket-split = { url = "github:abjelosevic88/pocket-homelab-cost-split/v0.10.3"; flake = false; };
    pocket-sphere = { url = "github:abjelosevic88/pocket-homelab-sphere/v0.6.3"; flake = false; };
    pocket-still = { url = "github:abjelosevic88/pocket-homelab-still/v0.4.3"; flake = false; };
    pocket-subtitles = { url = "github:abjelosevic88/pocket-homelab-subtitles/v0.6.5"; flake = false; };
    pocket-tables = { url = "github:abjelosevic88/pocket-homelab-tables/v0.5.3"; flake = false; };
    pocket-tasks = { url = "github:abjelosevic88/pocket-homelab-tasks/v0.11.2"; flake = false; };
    pocket-time = { url = "github:abjelosevic88/pocket-homelab-time/v0.4.3"; flake = false; };
    pocket-trails = { url = "github:abjelosevic88/pocket-homelab-trails/v0.4.3"; flake = false; };
    pocket-translate = { url = "github:abjelosevic88/pocket-homelab-translate/v0.3.3"; flake = false; };
    pocket-travel = { url = "github:abjelosevic88/pocket-homelab-travel/v0.17.0"; flake = false; };
    pocket-vault = { url = "github:abjelosevic88/pocket-homelab-vault/v0.2.5"; flake = false; };
    pocket-voice = { url = "github:abjelosevic88/pocket-homelab-voice/v0.12.1"; flake = false; };
    pocket-wallet = { url = "github:abjelosevic88/pocket-homelab-wallet/v0.4.3"; flake = false; };
    pocket-wardrobe = { url = "github:abjelosevic88/pocket-homelab-wardrobe/v0.4.3"; flake = false; };
    pocket-watch = { url = "github:abjelosevic88/pocket-homelab-watch/v0.11.10"; flake = false; };
    pocket-wealth = { url = "github:abjelosevic88/pocket-homelab-wealth/v0.4.3"; flake = false; };
    pocket-weather = { url = "github:abjelosevic88/pocket-homelab-weather/v0.6.4"; flake = false; };
    pocket-whiteboard = { url = "github:abjelosevic88/pocket-homelab-whiteboard/v0.6.3"; flake = false; };
    pocket-wishlist = { url = "github:abjelosevic88/pocket-homelab-whishlist/v0.7.11"; flake = false; };
  };

  outputs = { self, nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";
      lib = nixpkgs.lib;
      pkgs = import nixpkgs { inherit system; overlays = [ self.overlays.default ]; };
      catalog = import ./apps.nix { inherit lib; };
      # App bundles (pocket-install --bundle, pockethomelab.com/box/bundles); `base` is Pocket Box Lite.
      bundles = builtins.fromJSON (builtins.readFile ./bundles.json);
      unknown = lib.filter (slug: !(catalog ? ${slug}) || slug == "core")
        (bundles.base ++ bundles.flagship ++ lib.concatMap (b: b.apps) bundles.bundles);
      liteApps = assert lib.assertMsg (unknown == [ ]) "bundles.json names apps apps.nix doesn't have: ${toString unknown}"; bundles.base;
      # The box with just these apps (Pocket Core always). What a box that chose its apps runs: the
      # update and Install (modules/updater.py) build it from the release with the box's own list.
      # apps = null keeps every app; options are the per-app choices of apps.json ({"photos": {"driver":
      # "native", "immich": false}}), read by the modules through pocket.box.appOptions.
      boxSystem = { variant ? "box", apps ? null, options ? { } }: self.nixosConfigurations.${variant}.extendModules {
        # An app a later release no longer has is simply left out.
        modules = lib.optional (apps != null) { pocket.box.apps = lib.mkForce (lib.unique (lib.filter (slug: catalog ? ${slug} && slug != "core") apps)); }
          ++ lib.optional (options != { }) { pocket.box.appOptions = options; };
      };
      # Where Pocket Photos keeps its library, as pocket-install offers it (modules/services.nix):
      # what goes into apps.json's options.photos for each answer.
      photoChoices = {
        native = { driver = "native"; immich = false; };
        immich = { driver = "immich-bundled"; immich = true; };
        external = { driver = "immich-external"; immich = false; };
      };
      # The full ISO carries the box built for each answer, so the choice needs no rebuild (nor the
      # internet) on the first boot: apps.json's options then equal the ones the system was built with.
      photoSystems = lib.mapAttrs (_: photos: let options = { inherit photos; }; in {
        options = builtins.toJSON options;
        system = (boxSystem { inherit options; }).config.system.build.toplevel;
        systemEncrypted = (boxSystem { variant = "box-encrypted"; inherit options; }).config.system.build.toplevel;
      }) photoChoices;
    in
    {
      # pkgs.pocket.<slug> for every app in apps.nix.
      overlays.default = final: prev: {
        # The Go the apps are built with. Pocket Core requires Go 1.26.12 (stdlib security fixes, 0.69.2)
        # and the pinned nixpkgs may be older, so the apps get 1.26.12 until nixpkgs catches up (then
        # this falls back to nixpkgs' own Go). Only the Pocket apps use it; the rest of the system keeps
        # nixpkgs' Go and stays in the binary cache.
        pocketGo = let want = "1.26.12"; in
          if lib.versionOlder prev.go_1_26.version want then
            prev.go_1_26.overrideAttrs (_: {
              version = want;
              src = prev.fetchurl {
                url = "https://go.dev/dl/go${want}.src.tar.gz";
                hash = "sha256-e6hJwtfQxIXHm+RGcKNpMQbmwWrbNz2NUPkvW9EAPAE=";
              };
            })
          else prev.go_1_26;
        pocket = lib.mapAttrs (slug: app:
          final.callPackage ./lib/mkPocketApp.nix { buildGo126Module = final.buildGo126Module.override { go = final.pocketGo; }; } {
            inherit (app) pname version vendorHash npmDepsHash title;
            src = inputs.${app.input};
            runtime = (app.runtime or (_: [ ])) final;
            wrap = (app.wrap or (_: [ ])) final;
            postInstall = app.postInstall or "";
            npmFlags = app.npmFlags or [ ];
            webFiles = (app.webFiles or (_: { })) final;
          }) catalog;
      };

      lib = {
        inherit bundles boxSystem photoChoices;
        # slug → version of every app in this release. Pocket Core's per-app updates read it
        # (`nix eval --json <flake>#lib.appVersions`) without building or fetching any app.
        appVersions = lib.mapAttrs (_: app: app.version) catalog;
        boxToplevel = args: (boxSystem args).config.system.build.toplevel;
      };

      nixosModules.default = {
        imports = [ ./modules/box.nix ./modules/ai-sandbox.nix ];
        nixpkgs.overlays = [ self.overlays.default ];
        # The release: the commit's date and time (UTC) and revision ("dirty" for uncommitted work).
        pocket.box.release = {
          version = let d = self.lastModifiedDate or "197001010000"; in
            "${builtins.substring 0 4 d}.${builtins.substring 4 2 d}.${builtins.substring 6 2 d}.${builtins.substring 8 4 d}";
          rev = self.shortRev or self.dirtyShortRev or "dirty";
          flakeRev = self.rev or "";
        };
        system.configurationRevision = self.rev or self.dirtyRev or null;
      };

      # Pocket on your own NixOS: Pocket Core, the apps you list (they change with your rebuilds) and
      # an installer that lets Pocket Core install and update every other app, each in a Nix profile
      # of its own that rebuilds leave alone. Nothing of the appliance (network, users, time zone,
      # whole-system updates) touches your system. See docs/nixos.md.
      nixosModules.pocket = { config, lib, pkgs, ... }: {
        imports = [
          ./modules/box.nix
          ./modules/ai-sandbox.nix
          (lib.mkAliasOptionModule [ "services" "pocket" ] [ "pocket" "box" ])
        ];
        config = lib.mkIf config.pocket.box.enable {
          assertions = [{
            assertion = pkgs.stdenv.hostPlatform.system == system;
            message = "Pocket's NixOS module is built (and cached) for ${system} only.";
          }];
          pocket.box = {
            appliance = false;
            proxy.mode = lib.mkDefault "acme";
            # The apps come built by this release's own nixpkgs, as CI put them in the cache, not
            # rebuilt with yours.
            packages = lib.mapAttrs (slug: _: self.packages.${system}.${slug}) catalog;
            appUpdates.pinnedFlake = lib.mkDefault (if self ? rev then "github:abjelosevic88/pocket-homelab-box/${self.rev}" else "path:${self}");
            release = {
              version = let d = self.lastModifiedDate or "197001010000"; in
                "${builtins.substring 0 4 d}.${builtins.substring 4 2 d}.${builtins.substring 6 2 d}.${builtins.substring 8 4 d}";
              rev = self.shortRev or self.dirtyShortRev or "dirty";
              flakeRev = self.rev or "";
            };
            updates.cache = {
              url = lib.mkDefault "https://pocket-box.cachix.org";
              publicKey = lib.mkDefault "pocket-box.cachix.org-1:O8P8jwbI2OVtlC75SN+sbw3yBU18W3KWIqdgfoGpLYo=";
            };
          };
          nix.settings.experimental-features = [ "nix-command" "flakes" ];
        };
      };

      nixosConfigurations = {
        box = lib.nixosSystem {
          inherit system;
          modules = [ self.nixosModules.default ./hosts/box.nix ];
        };

        # The same system on an encrypted disk (pocket-install picks it when the PC has a TPM).
        box-encrypted = self.nixosConfigurations.box.extendModules {
          modules = [ ./hosts/encrypted.nix { pocket.box.updates.variant = "box-encrypted"; } ];
        };

        installer = lib.nixosSystem {
          inherit system;
          specialArgs = {
            boxSystem = self.nixosConfigurations.box.config.system.build.toplevel;
            boxSystemEncrypted = self.nixosConfigurations.box-encrypted.config.system.build.toplevel;
            inherit bundles catalog photoSystems;
            lite = false;
          };
          modules = [ ./hosts/installer.nix ];
        };

        # Pocket Box Lite: only Pocket Core and the base apps on the ISO; the rest come from the cache
        # on the first boot (the bundles picked in pocket-install) or later from Core → Install an app.
        installer-lite = lib.nixosSystem {
          inherit system;
          specialArgs = {
            boxSystem = (boxSystem { apps = liteApps; }).config.system.build.toplevel;
            boxSystemEncrypted = (boxSystem { variant = "box-encrypted"; apps = liteApps; }).config.system.build.toplevel;
            inherit bundles catalog;
            # Photos isn't among the base apps: it is downloaded on the first boot, built with the
            # answer then (photoChoices, written into apps.json).
            photoSystems = lib.mapAttrs (_: photos: { options = builtins.toJSON { inherit photos; }; }) photoChoices;
            lite = true;
          };
          modules = [ ./hosts/installer.nix ];
        };
      };

      packages.${system} = pkgs.pocket // {
        vm = self.nixosConfigurations.box.config.system.build.vm;
        iso = self.nixosConfigurations.installer.config.system.build.isoImage;
        iso-lite = self.nixosConfigurations.installer-lite.config.system.build.isoImage;
        lite = (boxSystem { apps = liteApps; }).config.system.build.toplevel;
        default = self.packages.${system}.iso;
      };

      checks.${system} = {
        engines = import ./tests/engines.nix { inherit self pkgs; };
        # Every bundle names apps the box has (bundles.json is read by pocket-install and the website).
        bundles = pkgs.runCommand "pocket-box-bundles" { } "echo ${toString liteApps} > $out";
        # Pocket Photos' library driver and the Immich add-on for every answer apps.json can hold (an
        # evaluation test: nix build .#checks.x86_64-linux.photos-drivers, or nix flake check).
        photos-drivers = import ./tests/photos-drivers.nix { inherit self lib pkgs boxSystem photoChoices; };
        # Pocket on your own NixOS: Core's installs and updates survive rebuilds (a VM test with
        # stand-in apps: nix build -L .#checks.x86_64-linux.nixos-module).
        nixos-module = import ./tests/nixos-module.nix { inherit self pkgs lib; };
      };

      apps.${system}.vm = {
        type = "app";
        program = "${self.packages.${system}.vm}/bin/run-pocket-vm";
      };
    };
}
