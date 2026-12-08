{
  # Notifications are Lucent's (modules/nixos/lucent.nix). Its popups take Canoe's look: Canoe's
  # font (`sans`, at its 15 logical pixels, which is 11pt), solid colours from its palette (menu
  # silver, title bar navy), and square corners with a black frame.
  programs.lucent.settings = {
    # 15 seconds rather than 5, unless the program asks for its own. One that times out before
    # the pointer rests on it is kept, and counted by an iconlet on the desktop; double-clicking
    # that shows them again.
    general.timeout = 15000;

    theme = {
      preset = "opaque";
      font = "sans";
      app_name_size = 11;
      summary_size = 11;
      body_size = 11;
      background = "#C0C0C0";
      border = "#000000";
      border_top = "#000000";
      border_width = 2;
      radius = 0;
      padding = 10;
      app_name = "#000080";
      summary = "#000000";
      body = "#000000";
      accent = "#000080";
      progress_track = "#808080";
      progress_fill = "#000080";
      critical = "#800000";
    };
  };

  # Its count of missed notifications, an iconlet, goes in the top-right corner, by the popups, and
  # stays above windows, where it can be seen.
  programs.canoe.settings.rules = [
    {
      match_app_id = "lucent";
      icon_anchor = "top-right";
      icon_above_windows = true;
    }
  ];
}
