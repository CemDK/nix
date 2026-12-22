_:
let
  anchor = "com.apple/dev-servers"; # evaluated by the stock `anchor "com.apple/*"` in /etc/pf.conf
  # Wi-Fi and wired networks; Tailscale and WireGuard come in through utun interfaces, which stay open.
  networks = toString (builtins.genList (n: "en${toString n}") 21);
  # Open for T3 Code (3773) and AirPlay (5000, 7000). Not ssh (22) nor macOS' own services (49152 and up).
  ports = "1024:3772 3774:4999 5001:6999 7001:49151";
  rule = "block drop in quick on { ${networks} } proto tcp from any to any port { ${ports} } flags S/SA";
in
{
  # The dev servers of the ENNE platform listen on every network; without this, anyone in the same Wi-Fi opens them.
  # macOS' own firewall would close them over Tailscale too, since it goes by program, not by network.
  # Re-applied every minute: pf.conf reloads and macOS updates can drop the anchor.
  launchd.daemons.dev-servers-net.serviceConfig = {
    ProgramArguments = [
      "/bin/sh"
      "-c"
      "/sbin/pfctl -q -e 2>/dev/null; echo '${rule}' | /sbin/pfctl -q -a ${anchor} -f -"
    ];
    RunAtLoad = true;
    StartInterval = 60;
  };
}
