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
      "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAjpL+p+kwtIXDixMA8rYqM++QeXciRJca46Qu++G2CFrBx7HKWt2MVjfbk7UWpPGGcbNUV5YwN2ZDBN23pk3h6X/DyEdeylMtSxz3hKz9iSl0699ERIwtJ+Ej4azN6PKu6m3S4gBatcH46myJm/3G1Jc1IjG7rt1Knhf1eAdLsBGpdYtNdK7noVQ17gXeF4KCm689VWixD5sv9o9MJHbJTNF0hQUg7YkI3WjuQVmezVcSZUdNBFRngyt+Aaq6ucLElZYOG2i4rosm04GWmwmzxiUoD/vMprmdpGvD0MoCnGGA7Mg63NWAw48xBBW2O+X4FkG2jO7Vro2nzdHGJx3JcktNm3fAHc6WcL3zKkl7DCO2JpmdJMotrgbMZMWwJgqh35MgRuER3r73iwjhqaYiAV23uzMOJFrst3IMAHfleq4OUDwXM/5nY7DWzFgQb1fMo1IsQEG/WM/pgNgnH8ASKHQVO1Mq8IniPdIkaG2SyOj7MD+1CgDLvU304WDYs0iTTepM9qpl1P8ktAXzfJI9FCafPS15B7czurKa+uFtZJDUjY/nZjHXMfcuT+wzfoieHwdpEwePBIqmYdsGHzzViW93hQ/Dl8z3psx5x0TSne1Mq2q4o8znfzniCKWPgtMeQENxldFhhnCetoI4wFubcQJHHQUa4OzLInReWMRIUwEIuw0qVDlLNc4S8kIIHfwsB+f7mxiXvX+RnRQ7OyUkrV5lydT+gftpR1eJzQ9ZsxPe3Ugb2nOYV+OS0SZ/9J929JFkV3bB0woPiFevub1y4feixBMrhRq9ltfswtBf+SzF9gwR1kDkOzl2hsUz87oFvYWM9oG+A15NIoS6fycTUo1G/DWMsmiAY7Hm9EnW18ZxC7G6jKvznSww6+gCfTEooF2+W+lBmKZvSP+8hAOE2mBguecNNJbHKw9xq6GmHbFQo8+fRYS/tV9J39lAWk4ma1DtNb0OTGjkRFO900Lw/+bd8cquo22Lh7qylIRierKsr2z4qIXi7IUUJ853JatUt74EBH8wFTBRuQBH8LKgvqNbezO8BYzRmzzK5oUgfxnbHi7Gjgp7wCLOcAKYIO1OAR8nvBv+kaOY9DKcTACanbXMAlQWn2A5NfD4KHIwie1PzBXrgw8Oxr/EViprP9xC6ckgKjAH2Xx+Ojwvl9BxCjKuNnnOrMKuFEFpaSw0wtqvXoq0GHpWNJhqQpdbzL+O1mWSCxyzuciyQK5K+W6BidcqjbibZJSz7h9xGO1TBbH+x7sFflOlGYv9Xfm62tM5m1hYtc4ZmC4LcyZ7jYJIM23E1u+kDteptJjgFIOLmwJ56ORiLBoFdtB8+V/gW9F+4kDLgOnqhhWZ0PD9kj+Gz00NSI9B5LMPZN5z0s5GdVyPU/RPd4lQVF6ga7qKMVXoVmfSU+xMlSAOwy0yV63Mx3o0s1oI3dYCGA99HzGOuiceq3xTm5r+aDH4muKY7j9+4nhnVHqHcbT3IQY9N1vVDsW3VJbf4IFh/9MjCZ0A3y6rnH1lYpi8W/t907pHGC6RS41UjyQii4biAWEAurOPpoDzXW3P84tKbsfz0dPtC9qGOzE/UnvlEas/k5hLp5sXdbgjBazZab+ljIbKaSxjEpEpxKCYNcwYEN2onhxLq38deum6iZmd1UKcaiSnnUP9EmGNxaH/Gk4X45uW93RqY7+ds5fCOdmptEEJT0oMe7L0WuXSQW7VZxvnwMYHFppIKAm/WxEXyLpNAEqLlRncDQvJDo/q0tQQfMDnN8NS+qhNe07rteuAtMJ6bHQURJeE cauterium@laptop"
      "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAWD1WWKl8E0Nq0MesvW1K5eDku6Ok6/tWJTGWcujAUKpjBwf821HZvWj+E3ym6EZ5XbFMizIrMbNS8/hAZ6HSJMQzrqlNex8b7P6w2pHT+xBRo0PnIJlkS91diQ4N8K/yR+0PvL7uF2dsG+KnPXvMMyjL5aCzAlOGdtdArM24RKq6eAUNIlWm8ATutC5QEVmY/9H6RDSYZy37vGoQpUhldyG+0IlPNVN6iZXcYHtoA5WS7/eLnU52IefZDRxLwHMSIRVtP+Algh80r9DjOXgOm5x8Fc8fgh/CzpFsAWsjtoXgeLtlH1+wagV5LkzvU/JSgQBOpxQkh1RNw1iffYQCc17CmJmwcfFY152vypJHFmgCB8ZG0ezhOVZm+qIm96D/SX8PThWj9BLdrelI/IZjzmggqpybVLz1gAx/rh/ZBKki4qOQmi/1uHPJfm93WuHbRMW4gZXiuSG8n/45WjgC2IbnqkjZZMtzGlvi0/s6MQuQgB9Hk6JcruqER8WzZsGPQiceWG8cQo2rdZJ+f7UReTo7PUSFF+EmEHFwkwLRzjxY33y6bg6ofbIU0H0dYez4UYNp8O8Ui/yxYZ7CcA+Zyv+KWVsBnOqu6aaKKNkp+KKHZ0SpjrgMmdVQ8/NX/OZdiKO1gwe3aMw1nkJYcoTvUx1sCUN0xXRoridKm5EmN8G//YoJf7qEi/J+mTqg62IkOpGyp9eDOC1/HwEHETHxnTayKWZnGuPQNs+pMZO1zpGpVVGJApQq33KeV7/4colWhh8bfi/x+D6sRunZffWGQjZ8RDXwJKHp0AgYXcIymtW1eo7i94kSE9mpHae02VoPKh3N85RDQEIWQt/dcyKte1TyoD2ZJ+C7Al5K62Mh+5TcP1oEByK0a5Zjvt8+4VfSyEmYbdborTpGsDOvIPHMXqwN5j8bmvT2l61EvVSGpFeAP5NFxOigw6YgkbUXzuLlsRF64GDSJrP2vSf12SPVfNqrJMrKfhrk7xn027GEb35RtwXUuFNFSAbWnqzcvXcUYCDNkmzLLXiXMfZqVrhOdDdLsurvOwUWPqTQSTZWg5dbLHyk0tSVYLi4WDozXPs1vwfBYsuD/nOACz4+g7cHf09ZoANur8Q3myEYaJAnWLyvagoVLlwk70iF+bWNVMTGaueISrZhVOts8deflj5XezK3/KeSS4No3LJDuDx/Yu/rZt2xfFGOXsBxANubGM4P1kSoZprBTkGv+x8fpqfVxFHTif6hWgFeUrGUkI3yPO+5lwDNLcPjL6xBDg8ef1mXehpOOESwUHdNJqn+HLgHB/fh/xdrCPmUhtMStK1B67DOLTmpz5qYoFA7V5YLT6yAKnB6uye4IKVIjcssDrdyuTU2Hy37P2+KSbukG6Zzehe6m5weGYmg3/q0c0lJTDTOE8wqUmD2TwqBuXS96y3DBCqYAWPFJR4k1ByCrVHK5lLyIQr+O6txgkwcNxsm6ixL98cYuPrnB6+/MCdk0RHCcEXiwhss/loENMCy/sMcM5Wcam9q8xwK91KSIxs7HREi9vw1tg3qLKH+9xwWLkKeJyy5VFNAY7vqR7u7x+cmRdJB2KLgV6jjLaTlTIZdHCJsLWkTFSG5qpOLc9FVgVTKBUrU3H3dC+199c3MW3KK4bzYO1zR8nkqHfT7ZAqVcEdKBB21Y+E81p6NpA/O5up2mUhGBkOX93GV3qr5HzBXE5u8zuPNuP3Z2m8xM+xrREHT9wxGSuFqTn5UXhrOSSI5DYX708YA+/CEh92MAbfC2NPDNxzODr6KO8pRpbfXAKkP cauterium@desktop"
    ];

    users.users.root.openssh.authorizedKeys.keys = [
      "ssh-mldsa44-ed25519 AAAAE3NzaC1tbGRzYTQ0LWVkMjU1MTkAAAVAWD1WWKl8E0Nq0MesvW1K5eDku6Ok6/tWJTGWcujAUKpjBwf821HZvWj+E3ym6EZ5XbFMizIrMbNS8/hAZ6HSJMQzrqlNex8b7P6w2pHT+xBRo0PnIJlkS91diQ4N8K/yR+0PvL7uF2dsG+KnPXvMMyjL5aCzAlOGdtdArM24RKq6eAUNIlWm8ATutC5QEVmY/9H6RDSYZy37vGoQpUhldyG+0IlPNVN6iZXcYHtoA5WS7/eLnU52IefZDRxLwHMSIRVtP+Algh80r9DjOXgOm5x8Fc8fgh/CzpFsAWsjtoXgeLtlH1+wagV5LkzvU/JSgQBOpxQkh1RNw1iffYQCc17CmJmwcfFY152vypJHFmgCB8ZG0ezhOVZm+qIm96D/SX8PThWj9BLdrelI/IZjzmggqpybVLz1gAx/rh/ZBKki4qOQmi/1uHPJfm93WuHbRMW4gZXiuSG8n/45WjgC2IbnqkjZZMtzGlvi0/s6MQuQgB9Hk6JcruqER8WzZsGPQiceWG8cQo2rdZJ+f7UReTo7PUSFF+EmEHFwkwLRzjxY33y6bg6ofbIU0H0dYez4UYNp8O8Ui/yxYZ7CcA+Zyv+KWVsBnOqu6aaKKNkp+KKHZ0SpjrgMmdVQ8/NX/OZdiKO1gwe3aMw1nkJYcoTvUx1sCUN0xXRoridKm5EmN8G//YoJf7qEi/J+mTqg62IkOpGyp9eDOC1/HwEHETHxnTayKWZnGuPQNs+pMZO1zpGpVVGJApQq33KeV7/4colWhh8bfi/x+D6sRunZffWGQjZ8RDXwJKHp0AgYXcIymtW1eo7i94kSE9mpHae02VoPKh3N85RDQEIWQt/dcyKte1TyoD2ZJ+C7Al5K62Mh+5TcP1oEByK0a5Zjvt8+4VfSyEmYbdborTpGsDOvIPHMXqwN5j8bmvT2l61EvVSGpFeAP5NFxOigw6YgkbUXzuLlsRF64GDSJrP2vSf12SPVfNqrJMrKfhrk7xn027GEb35RtwXUuFNFSAbWnqzcvXcUYCDNkmzLLXiXMfZqVrhOdDdLsurvOwUWPqTQSTZWg5dbLHyk0tSVYLi4WDozXPs1vwfBYsuD/nOACz4+g7cHf09ZoANur8Q3myEYaJAnWLyvagoVLlwk70iF+bWNVMTGaueISrZhVOts8deflj5XezK3/KeSS4No3LJDuDx/Yu/rZt2xfFGOXsBxANubGM4P1kSoZprBTkGv+x8fpqfVxFHTif6hWgFeUrGUkI3yPO+5lwDNLcPjL6xBDg8ef1mXehpOOESwUHdNJqn+HLgHB/fh/xdrCPmUhtMStK1B67DOLTmpz5qYoFA7V5YLT6yAKnB6uye4IKVIjcssDrdyuTU2Hy37P2+KSbukG6Zzehe6m5weGYmg3/q0c0lJTDTOE8wqUmD2TwqBuXS96y3DBCqYAWPFJR4k1ByCrVHK5lLyIQr+O6txgkwcNxsm6ixL98cYuPrnB6+/MCdk0RHCcEXiwhss/loENMCy/sMcM5Wcam9q8xwK91KSIxs7HREi9vw1tg3qLKH+9xwWLkKeJyy5VFNAY7vqR7u7x+cmRdJB2KLgV6jjLaTlTIZdHCJsLWkTFSG5qpOLc9FVgVTKBUrU3H3dC+199c3MW3KK4bzYO1zR8nkqHfT7ZAqVcEdKBB21Y+E81p6NpA/O5up2mUhGBkOX93GV3qr5HzBXE5u8zuPNuP3Z2m8xM+xrREHT9wxGSuFqTn5UXhrOSSI5DYX708YA+/CEh92MAbfC2NPDNxzODr6KO8pRpbfXAKkP cauterium@desktop"
    ];

    services.openssh = {
      enable = true;
      ports = [22];
      openFirewall = true;

      # Only offer the hybrid post-quantum host key.
      hostKeys = [
        {
          type = "mldsa44-ed25519";
          path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
        }
      ];

      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        AllowUsers = ["cauterium"];
        UseDns = false;
        X11Forwarding = false;
        PermitRootLogin = "no";

        # Require post-quantum key exchange and 256-bit AEAD encryption.
        KexAlgorithms = [
          "mlkem768x25519-sha256"
          "mlkem768nistp256-sha256"
          "sntrup761x25519-sha512"
          "sntrup761x25519-sha512@openssh.com"
        ];
        Ciphers = [
          "chacha20-poly1305@openssh.com"
          "aes256-gcm@openssh.com"
        ];
        Macs = [
          "hmac-sha2-512-etm@openssh.com"
        ];
        HostKeyAlgorithms = "ssh-mldsa44-ed25519";

        # Only accept post-quantum user keys.
        PubkeyAcceptedAlgorithms = "ssh-mldsa44-ed25519";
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
