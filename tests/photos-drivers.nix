# Pocket Photos' library driver (modules/services.nix) for each choice apps.json can carry: what Photos is
# told, whether Immich runs, and what release.json records for pocket-box-apply. Evaluation only.
#
#   nix build .#checks.x86_64-linux.photos-drivers
{ self, lib, pkgs, boxSystem, photoChoices }:

let
  box = options: (boxSystem { inherit options; }).config;
  cases = {
    # Every box from before the choice: no options at all.
    default = { config = self.nixosConfigurations.box.config; driver = "immich-external"; immich = true; told = "immich-external"; bundled = null; };
    native = { config = box { photos = photoChoices.native; }; driver = "native"; immich = false; told = "native"; bundled = null; };
    immich = { config = box { photos = photoChoices.immich; }; driver = "immich-bundled"; immich = true; told = "immich-bundled"; bundled = null; };
    external = { config = box { photos = photoChoices.external; }; driver = "immich-external"; immich = false; told = "immich-external"; bundled = null; };
    # The Pocket library with the add-on switched on by Core (a move to Immich under way).
    native-moving = { config = box { photos = { driver = "native"; immich = true; }; }; driver = "native"; immich = true; told = "native"; bundled = "auto"; };
    # The add-on alone: the driver's default stays.
    addon-only = { config = box { photos = { immich = false; }; }; driver = "immich-external"; immich = false; told = "immich-external"; bundled = null; };
    # The box's Immich switched off under the bundled driver: Photos must still start.
    bundled-off = { config = box { photos = { driver = "immich-bundled"; immich = false; }; }; driver = "immich-bundled"; immich = false; told = "immich-external"; bundled = null; };
    # Nonsense in apps.json never stops a box from building.
    unknown = { config = box { photos = { driver = "picasa"; immich = "yes"; }; }; driver = "immich-external"; immich = true; told = "immich-external"; bundled = null; };
  };
  check = name: c:
    let
      cfg = c.config;
      env = cfg.systemd.services.pocket-photos.environment;
      release = builtins.fromJSON cfg.environment.etc."pocket-box/release.json".text;
      want = {
        driver = c.driver;
        immich = c.immich;
        immichService = c.immich;
        LIBRARY_DRIVER = c.told;
        IMMICH_URL = c.immich;
        IMMICH_BUNDLED = c.bundled;
        releasePhotos = { inherit (c) driver immich; };
        releaseOptions = cfg.pocket.box.appOptions;
      };
      got = {
        inherit (cfg.pocket.box.photos) driver immich;
        immichService = cfg.services.immich.enable;
        LIBRARY_DRIVER = env.LIBRARY_DRIVER or null;
        IMMICH_URL = env ? IMMICH_URL;
        IMMICH_BUNDLED = env.IMMICH_BUNDLED or null;
        releasePhotos = release.photos;
        releaseOptions = release.options;
      };
    in
    lib.assertMsg (got == want) "photos ${name}: expected ${builtins.toJSON want}, got ${builtins.toJSON got}";
  # A box without Photos runs no Immich, whatever apps.json says.
  noPhotos = (boxSystem { apps = [ "notes" ]; options = { photos = photoChoices.immich; }; }).config.services.immich.enable == false;
in
assert lib.all (x: x) (lib.mapAttrsToList check cases);
assert lib.assertMsg noPhotos "a box without Pocket Photos must not run Immich";
pkgs.runCommand "pocket-box-photos-drivers" { } ''
  echo ${lib.concatStringsSep " " (lib.attrNames cases)} > $out
''
