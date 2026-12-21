{...}: {
  flake.nixosModules.secrets = {config, ...}: {
    sops.defaultSopsFile = ../../secrets/secrets.yaml;
    sops.defaultSopsFormat = "yaml";
    sops.age.keyFile = "${config.users.users.cauterium.home}/.config/sops/age/key.txt";
    # /home is a separate filesystem and is not mounted when the activation script
    # runs from the initrd. Install secrets from a systemd service after local-fs.
    sops.useSystemdActivation = true;
  };
}
