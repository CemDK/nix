{
  config,
  lib,
  pkgs,
  options,
  secrets,
  ...
}:
let
  cfg = config.wakatime;
  isHomeManager = options ? home;
  configFile = "${config.common.home}/.config/wakatime/.wakatime.cfg";
  toIni = lib.generators.toKeyValue {
    mkKeyValue = lib.generators.mkKeyValueDefault { } " = ";
  };

  homeConfig = hmConfig: {
    home = {
      packages = [ cfg.package ];
      sessionVariables.WAKATIME_HOME = dirOf configFile;
      file.".wakatime.cfg".source = hmConfig.lib.file.mkOutOfStoreSymlink configFile;
    };
  };
in
{
  # ============================================================================
  # OPTIONS
  # ============================================================================
  options.wakatime = {
    package = lib.mkPackageOption pkgs "wakatime-cli" { };
    sopsFile = lib.mkOption {
      type = lib.types.path;
      default = secrets + "/dev/secrets.yaml";
      description = "sops file holding wakapi/api_url and wakapi/api_key.";
    };
    settings = lib.mkOption {
      type =
        with lib.types;
        attrsOf (oneOf [
          str
          bool
          int
        ]);
      default = { };
      example = {
        hide_file_names = true;
      };
      description = "Extra entries for the [settings] section of .wakatime.cfg.";
    };
  };

  # ============================================================================
  # CONFIG
  # ============================================================================
  config = lib.mkMerge [
    {
      sops.secrets = {
        "wakapi/api_url".sopsFile = cfg.sopsFile;
        "wakapi/api_key".sopsFile = cfg.sopsFile;
      };
      sops.templates."wakatime.cfg" = {
        path = configFile;
        content = ''
          [settings]
          api_url = ${config.sops.placeholder."wakapi/api_url"}
          api_key = ${config.sops.placeholder."wakapi/api_key"}
        ''
        + toIni cfg.settings;
      };
    }
    (
      if isHomeManager then
        homeConfig config
      else
        {
          sops.age.sshKeyFile = lib.mkDefault "/etc/ssh/ssh_host_ed25519_key";
          sops.templates."wakatime.cfg".owner = config.common.user;
          home-manager.users.${config.common.user} = { config, ... }: homeConfig config;
        }
    )
  ];
}
