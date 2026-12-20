{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.common) user;

  # No <forward> and no <ip>: guests on this bridge reach neither the internet nor the host.
  # Fixed UUID so re-defining on every libvirtd start updates the network instead of colliding.
  isolatedNetwork = pkgs.writeText "libvirt-isolated.xml" ''
    <network>
      <name>isolated</name>
      <uuid>72ba0237-2be1-4b7c-8f7a-1538befabea2</uuid>
      <bridge name="virbr-isolated" stp="on" delay="0"/>
    </network>
  '';

  # No <forward>, but the host has an address: host <-> guest only, e.g. SSH into an analysis VM.
  # DNS is off so guests can't tunnel out through the host's resolver; dnsmasq still does DHCP.
  hostonlyBridge = "virbr-hostonly";
  hostonlyNetwork = pkgs.writeText "libvirt-hostonly.xml" ''
    <network>
      <name>hostonly</name>
      <uuid>114bfd09-7cef-49ce-9c76-e71643b7a6b1</uuid>
      <bridge name="${hostonlyBridge}" stp="on" delay="0"/>
      <dns enable="no"/>
      <ip address="192.168.123.1" netmask="255.255.255.0">
        <dhcp>
          <range start="192.168.123.100" end="192.168.123.200"/>
        </dhcp>
      </ip>
    </network>
  '';
in
{
  # QEMU/KVM VMs managed through virt-manager
  virtualisation.libvirtd = {
    enable = true;
    qemu.swtpm.enable = true; # TPM 2.0, required by Windows 11
    onBoot = "ignore"; # never resume VMs that were running at shutdown
  };

  # Nothing at boot: libvirtd is socket-activated when virt-manager/virsh connects,
  # and libvirt-guests rides along so running VMs are still suspended on host shutdown.
  systemd.services.libvirtd.wantedBy = lib.mkForce [ ];
  systemd.services.libvirt-guests.wantedBy = lib.mkForce [ "libvirtd.service" ];

  virtualisation.spiceUSBRedirection.enable = true;
  programs.virt-manager.enable = true;

  users.users.${user}.extraGroups = [ "libvirtd" ];

  # Windows guest drivers ISO, next to the VM disks so virt-manager's "Browse" finds it.
  # The virtio-win package is the unpacked ISO; its src is the ISO itself.
  systemd.tmpfiles.rules = [
    "d /var/lib/libvirt/images 0711 root root -"
    "L+ /var/lib/libvirt/images/virtio-win.iso - - - - ${pkgs.virtio-win.src}"
  ];

  systemd.services.libvirt-networks = {
    description = "Define and start declarative libvirt networks";
    after = [ "libvirtd.service" ];
    partOf = [ "libvirtd.service" ];
    wantedBy = [ "libvirtd.service" ];
    path = [ config.virtualisation.libvirtd.package ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for net in isolated:${isolatedNetwork} hostonly:${hostonlyNetwork}; do
        name=''${net%%:*}
        virsh net-define ''${net#*:}
        virsh net-autostart "$name"
        virsh net-info "$name" | grep -q '^Active:.*yes' || virsh net-start "$name"
      done
    '';
  };

  # Guests on the host-only bridge may answer the host (SSH replies) and ask for DHCP,
  # but can't open connections to any host port, including the globally allowed ones.
  networking.firewall.extraCommands = ''
    ip46tables -I nixos-fw 1 -i ${hostonlyBridge} -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    iptables -I nixos-fw 2 -i ${hostonlyBridge} -p udp --dport 67 -j ACCEPT
    ip46tables -I nixos-fw 3 -i ${hostonlyBridge} -j nixos-fw-refuse
  '';
}
