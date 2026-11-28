{
  # Colmena deploys from zebul as root over Tailscale SSH (network.nix), which needs neither a
  # password for sudo nor a touch of the YubiKey for each of colmena's SSH sessions.
  deployment.targetHost = "mimas.tail0e0e4.ts.net";
  deployment.targetUser = "root";
}
