# Keep the `az login` in ~/.azure alive. Microsoft's sign-in service drops a refresh token that
# goes 90 days without being used, after which every `az` command needs a fresh login. Asking
# for an access token once a week uses it, and resets that clock.
{ pkgs, ... }:

{
  systemd.user.services.az-keepalive = {
    description = "Use the Azure CLI login so it doesn't expire from inactivity";
    path = [ pkgs.azure-cli ];
    serviceConfig.Type = "oneshot";
    script = "az account get-access-token --output none";
  };

  systemd.user.timers.az-keepalive = {
    description = "Weekly use of the Azure CLI login";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "weekly";
      RandomizedDelaySec = "1h";
      Persistent = true;
    };
  };
}
