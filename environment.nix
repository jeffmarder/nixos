{
  my = {
    identity = {
      username = "jsm";
      name = "Jeff Marder";
      email = "jeffmarder@fastmail.com";
    };

    core = {
      shell = "zsh";
      editor = "helix";
    };

    desktop = {
      environment = "plasma";
      browser = "vivaldi";
      terminal = "kitty";

      font.family = "Noto Sans";
      font.size = 11;
    };

    features = {
      development.enable = true;
      virtualization.enable = true;
      productivity.enable = true;
      media.enable = true;
      gaming.enable = true;
    };

    network = {
      netbird.enable = true;
      mullvad.enable = true;
      ssh.enable = true;
    };

    system = {
      bluetooth.enable = true;
      printing.enable = true;
      snapshots.enable = true;
    };
  };
}
