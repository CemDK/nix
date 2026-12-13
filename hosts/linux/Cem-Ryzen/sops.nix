{
  config,
  lib,
  pkgs,
  ...
}:
let
  keyFile = "${config.xdg.configHome}/sops-nix/ssh_ed25519_key";
in
{
  # ============================================================================
  # SECRETS (sops-nix)
  # ============================================================================
  sops.age.sshKeyFile = keyFile;

  home.activation.sopsMachineKey = lib.hm.dag.entryBetween [ "sops-nix" ] [ "writeBoundary" ] ''
    if [[ ! -f ${keyFile} ]]; then
      run mkdir -p ${dirOf keyFile}
      run ${pkgs.openssh}/bin/ssh-keygen -q -t ed25519 -N "" -C sops -f ${keyFile}
      echo "New sops machine key, add it to .sops.yaml: $(cat ${keyFile}.pub)"
    fi
  '';
}
