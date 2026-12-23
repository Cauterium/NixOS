{
  self,
  inputs,
  ...
}: {
  flake.nixosConfigurations.server = inputs.nixpkgs.lib.nixosSystem {
    modules = [
      self.nixosModules.server
      self.nixosModules.server-home-manager
    ];
  };

  flake.nixosModules.server = {
    pkgs,
    config,
    lib,
    ...
  }: {
    imports = [
      inputs.stylix.nixosModules.stylix
      inputs.home-manager.nixosModules.default
      inputs.sops-nix.nixosModules.sops
      inputs.disko.nixosModules.disko

      self.nixosModules.server-hardware

      self.nixosModules.bootloader
      self.nixosModules.common
      self.nixosModules.nixos-helper
      self.nixosModules.secrets
      self.nixosModules.stylix
    ];

    networking.hostName = "server"; # Define your hostname.

    # Configure network proxy if necessary
    # networking.proxy.default = "http://user:password@proxy:port/";
    # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

    # Headless server: show kernel/udev boot messages instead of a graphical splash.
    boot.plymouth.enable = lib.mkForce false;
    boot.consoleLogLevel = lib.mkForce 4;
    boot.kernelParams = lib.mkForce [];

    # Configure keymap in X11
    services.xserver.xkb = {
      layout = "de,de";
      variant = "neo_qwertz,";
      options = "grp:alt_shift_toggle";
    };
    # Use scripted networking with the static bridge below instead of NetworkManager.
    networking.networkmanager.enable = false;

    system.autoUpgrade = {
      enable = true;
      flake = "${config.users.users.cauterium.home}/.config/NixOS-System#server";
      dates = "weekly";
      randomizedDelaySec = "45min";
      allowReboot = true;
    };

    # systemd.timers.auto-reboot = {
    #   wantedBy = ["timers.target"];
    #   timerConfig = {
    #     OnCalendar = "*-*-* 03:00:00";
    #     Unit = "reboot.target";
    #   };
    # };

    environment.systemPackages = with pkgs; [
      home-manager
      sops
      wget
    ];

    systemd.services.syncthing.environment.STNODEFAULTFOLDER = "true";

    sops.secrets = {
      "syncthing-server-key" = {
        restartUnits = ["syncthing.service"];
      };
      "syncthing-server-cert" = {
        restartUnits = ["syncthing.service"];
      };
    };

    services.syncthing = {
      enable = true;
      user = "cauterium";
      dataDir = "/home/cauterium/Documents/Syncthing";
      configDir = "/home/cauterium/.config/syncthing";
      key = config.sops.secrets."syncthing-server-key".path;
      cert = config.sops.secrets."syncthing-server-cert".path;
      overrideDevices = true;
      overrideFolders = true;
      settings = {
        devices = {
          "desktopWindows".name = "Cauterium Windows Desktop";
          "desktopWindows".id = "QWV22F5-CAXFX6T-FAK4TEJ-PTSK77W-Z7KSJ3Y-Q46ERZH-RNBO423-TYAIGAZ";

          "laptop".name = "Cauterium Laptop";
          "laptop".id = "2TOM6AA-TPE6FTC-VDKCZPE-JFYYF4W-RPN2JOK-UTICZF2-XZCR7JX-QTON6Q7";

          "smartphone".name = "Cauterium Smartphone";
          "smartphone".id = "SI7QZUL-L726FJW-SXHCXLH-AU2RMYW-Q7K66K2-I4L7LAH-J7CLJCW-CP2HGAC";

          "tablet".name = "Cauterium Tablet";
          "tablet".id = "TBPZLHI-AA5ZGAI-DS4BOUJ-WXQZKFD-QSIXLFV-XFWCLPC-CDBQKJX-RB7I7AZ";

          "desktopLinux".name = "Cauterium NixOS Desktop";
          "desktopLinux".id = "S4365A4-Y7Q4I5K-VQMQZOH-EZQSETS-OUPNT6L-IUIJP5N-TSA4TJS-JMEXYQ2";
        };
        folders = {
          "Obsidian" = {
            path = "/home/cauterium/Sync/Obsidian";
            devices = ["desktopWindows" "desktopLinux" "laptop" "tablet" "smartphone"];
            ignorePatterns = [
              "workspace*.json"
              ".obsidian/plugins/**/cache.json"
            ];
            ignorePerms = true;
          };
          "Zotero" = {
            path = "/home/cauterium/Sync/Zotero";
            devices = ["desktopWindows" "desktopLinux" "laptop"];
            ignorePerms = true;
          };
        };
      };
    };

    services.borgbackup.jobs.syncthing-backup = {
      paths = ["/home/cauterium/Sync"];
      doInit = true;
      encryption.mode = "none";
      repo = "/home/cauterium/Backup";
      compression = "auto,zstd";
      startAt = "daily";
      prune.keep = {
        within = "1d";
        daily = 7;
        weekly = 4;
      };
    };

    services.uptime-kuma = {
      enable = true;
      settings = {
        HOST = "0.0.0.0";
        PORT = "3001";
      };
    };

    services.ntfy-sh = {
      enable = true;
      settings = {
        base-url = "http://192.168.178.100:2586";
        listen-http = ":2586";
      };
    };

    services.smartd = {
      enable = true;
      autodetect = true;
      # Schedule daily short self-tests and weekly long self-tests.
      defaults.autodetected = "-a -o on -S on -s (S/../.././02|L/../../7/04)";
    };

    services.blocky = {
      enable = true;
      settings = {
        ports.dns = 53;
        upstreams.groups.default = ["https://unfiltered.joindns4.eu/dns-query"];
        bootstrapDns = {
          upstream = "https://unfiltered.joindns4.eu/dns-query";
          ips = ["86.54.11.100" "86.54.11.200"];
        };

        blocking = {
          denylists = {
            main-lists = [
              "/etc/blocky/customBlocklist.txt"
              "https://big.oisd.nl/domainswild"
              "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/wildcard/pro.txt"
              "https://raw.githubusercontent.com/hagezi/dns-blocklists/main/wildcard/tif.txt"
            ];
          };
          allowlists = {
            main-lists = [
              "/etc/blocky/customAllowlist.txt"
            ];
          };

          clientGroupsBlock = {
            default = ["main-lists"];
          };
        };

        caching = {
          minTime = "5m";
          maxTime = "30m";
          prefetching = true;
        };
      };
    };

    virtualisation.libvirtd = {
      enable = true;
      onBoot = "start";
      onShutdown = "shutdown";
    };

    # TODO this is a VERY hacky solution
    systemd.services.home-assistant-vm = {
      description = "Home Assistant VM (attach Zigbee USB device)";
      wantedBy = ["multi-user.target"];

      after = ["libvirtd.service" "libvirt-guests.service"];
      wants = ["libvirtd.service"];

      unitConfig = {
        RequiresMountsFor = ["/home"];
        # Retry indefinitely until the USB device/VM is ready.
        StartLimitIntervalSec = 0;
      };

      script = ''
        set -eu
        xml="/home/cauterium/HASS VM/usb-device.xml"
        ${pkgs.libvirt}/bin/virsh --connect qemu:///system detach-device hass "$xml" >/dev/null 2>&1 || true
        ${pkgs.libvirt}/bin/virsh --connect qemu:///system attach-device hass "$xml"
      '';

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        Restart = "on-failure";
        RestartSec = "5";
      };
    };

    networking.useDHCP = false;
    networking.defaultGateway = "192.168.178.1";
    networking.nameservers = ["192.168.178.1"];
    networking.bridges.br0.interfaces = ["enp0s25"];
    networking.interfaces.br0 = {
      useDHCP = false;
      ipv4.addresses = [
        {
          "address" = "192.168.178.100";
          "prefixLength" = 24;
        }
      ];
    };

    # Enable the OpenSSH daemon.
    users.users.cauterium.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICi2KB2Y1XV32ikOY//PqejpxFiO8v0Tc+2K0eXKgQdk brenneisen.fabian+github@gmail.com"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHWKd3yFn05/+UlMMJ2P1wse6+I+Edefcg4Qa1TSSWa4 brenneisen.fabian+github@gmail.com"
    ];

    users.users.root.openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHWKd3yFn05/+UlMMJ2P1wse6+I+Edefcg4Qa1TSSWa4 brenneisen.fabian+github@gmail.com"
    ];

    services.openssh = {
      enable = true;
      ports = [22];
      openFirewall = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        AllowUsers = ["cauterium"];
        UseDns = false;
        X11Forwarding = false;
        PermitRootLogin = "no";
      };
    };

    # Open ports in the firewall.
    networking.firewall.allowedTCPPorts = [53 2586 3001 8123 22000];
    networking.firewall.allowedUDPPorts = [53 22000 21027];
    # Or disable the firewall altogether.
    # networking.firewall.enable = false;

    system.stateVersion = "26.05";
  };
}
