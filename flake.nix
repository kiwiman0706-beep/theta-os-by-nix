{
  description = "Theta OS — kiwi の NixOS 設定 (Hyprland + theta-theme)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    # 新しさが大事なものだけここから（Claude Code：安定版は版が古く、Remote Control などが使えない）
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # ArtCraft のクリエイティブ系（PhotoCraft など 7 本）。公式の AppImage を SHA-256 で固定してパッケージ化（非公式・x86_64 のみ）
    artcraft = {
      url = "github:ipeglin/artcraft-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # 「入っていないコマンド」をどのパッケージが持つかの一覧（毎週作られたものを使う）。comma（`, コマンド`）が使う
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, home-manager, artcraft, nix-index-database, ... }@inputs:
    let
      # ここを変えるとホスト名・ユーザー名が全ホストで変わる
      vars = {
        hostName = "theta";
        userName = "kiwi";
        repo = "github:kiwiman0706-beep/theta-os-by-nix";
      };

      overlay = final: prev: {
        # Claude Code は nixos-unstable の新しい版を使う（Nix で入れたものは claude update で更新できないので）
        claude-code = (import inputs.nixpkgs-unstable {
          inherit (prev.stdenv.hostPlatform) system;
          config.allowUnfree = true;
        }).claude-code;
        theta-fonts = final.callPackage ./pkgs/theta-fonts.nix { };
        theta-theme = final.callPackage ./pkgs/theta-theme { };
        theta-android = final.callPackage ./pkgs/theta-android { };
        artcraft = final.callPackage ./pkgs/artcraft { };
        theta-greeter = final.callPackage ./pkgs/theta-greeter { };
        theta-accounts = final.callPackage ./pkgs/theta-accounts { };
        theta-voice = final.callPackage ./pkgs/theta-voice { };
        theta-plymouth = final.callPackage ./pkgs/theta-plymouth { };
        theta-seal-ans = final.callPackage ./pkgs/theta-seal-ans { };
        theta-thumbnailers = final.callPackage ./pkgs/theta-thumbnailers { };
        theta-extra = final.callPackage ./pkgs/theta-extra { };
        theta-usb-update = final.callPackage ./pkgs/theta-usb-update { };
        sushi = final.callPackage ./pkgs/theta-sushi { inherit (prev) sushi; };  # Space のプレビューで EPUB も
        theta-music-hatch = final.callPackage ./pkgs/theta-music-hatch { };
      };

      mkHost = { name, system }:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs vars; flakeHost = name; };
          modules = [
            ./hosts/${nixpkgs.lib.removePrefix "theta-" name}
            ./modules/system
            { nixpkgs.overlays = [ overlay ]; }
            artcraft.nixosModules.default
            nix-index-database.nixosModules.nix-index
            home-manager.nixosModules.home-manager
            {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "bak";
                extraSpecialArgs = { inherit inputs vars; };
                users.${vars.userName} = import ./modules/home;
              };
            }
          ];
        };
    in
    {
      overlays.default = overlay;

      packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ] (system:
        let pkgs = import nixpkgs { inherit system; overlays = [ overlay ]; };
        in { inherit (pkgs) theta-theme theta-fonts; default = pkgs.theta-theme; }
          // nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
            inherit (pkgs) theta-music-hatch;
            # LiveUSB の ISO（result/iso/theta-os-live-….iso）
            live-iso = self.nixosConfigurations.theta-live.config.system.build.isoImage;
            # netinstall の USB（NixOS 公式の最小 ISO ＋ theta-netinstall。1.5GB ほど。文字の画面で聞いて、ネットから入れる）
            #   後ろに書き込める区画（THETA-DATA）が付いていて、USB に書いたあと theta-wifi.txt を置ける
            netinstall-iso = pkgs.callPackage ./netinstall/iso.nix {
              iso = (nixpkgs.lib.nixosSystem {
                inherit system;
                modules = [
                  "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
                  ./netinstall
                ];
              }).config.system.build.isoImage;
            };
            # インストール用の軽い USB（アプリを抜いた LiveUSB。入れ終わった Theta OS は同じ）
            live-mini-iso = (self.nixosConfigurations.theta-live.extendModules {
              modules = [ ({ config, lib, pkgs, ... }: {
                theta.apps = false;
                image.baseName = lib.mkOverride 40 "theta-os-installer-${config.system.nixos.label}-${pkgs.stdenv.hostPlatform.system}";
                isoImage.appendToMenuLabel = lib.mkOverride 40 " Theta OS Installer";
              }) ];
            }).config.system.build.isoImage;
          });

      nixosConfigurations = {
        # Windows + VirtualBox
        theta-vbox = mkHost { name = "theta-vbox"; system = "x86_64-linux"; };
        # Windows + VMware Workstation Pro（3D あり。おすすめ）
        theta-vmware = mkHost { name = "theta-vmware"; system = "x86_64-linux"; };
        # Windows + Hyper-V（GPU なし。予備に Sway）
        theta-hyperv = mkHost { name = "theta-hyperv"; system = "x86_64-linux"; };
        # Mac (Apple Silicon) + UTM
        theta-utm = mkHost { name = "theta-utm"; system = "aarch64-linux"; };
        # GPD Pocket 2（7 インチ・Core m3・US 配列）
        theta-gpd = mkHost { name = "theta-gpd"; system = "x86_64-linux"; };
        # MacBook Air 13 インチ（2012・8 GB・JIS 配列）
        theta-mba = mkHost { name = "theta-mba"; system = "x86_64-linux"; };
        # 将来の実機 PC
        theta-pc = mkHost { name = "theta-pc"; system = "x86_64-linux"; };
        # LiveUSB（USB から起動して試す。ISO を作る：nix build .#live-iso）
        theta-live = mkHost { name = "theta-live"; system = "x86_64-linux"; };
      };
    };
}
