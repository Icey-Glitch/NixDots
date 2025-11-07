{
  description = "fufexan's NixOS and Home-Manager flake";

  # inputs are managed by tack: see .tack/pins.toml (edit with `tack add`/`tack update`)
  outputs =
    { self, ... }@args:
    let
      inputs = (import ./.tack { overrides = args.tackOverrides or { }; }) // {
        inherit self;
      };

      extendedSelf = self // {
        inherit inputs;
      };
    in
    inputs.flake-parts.lib.mkFlake
      {
        inherit inputs;
        self = extendedSelf;
      }
      {
        systems = [ "x86_64-linux" ];

        imports = [
          ./hosts
          ./lib
          ./modules
          ./pkgs
          ./fmt-hooks.nix
          inputs.agenix-rekey.flakeModule
        ];

        perSystem =
          {
            config,
            pkgs,
            ...
          }:
          {
            devShells.default = pkgs.mkShell {
              packages = [
                pkgs.git
                pkgs.nil
                pkgs.statix
                pkgs.rage
                config.packages.repl
                config.agenix-rekey.package
                inputs.tack.packages.${pkgs.stdenv.hostPlatform.system}.default
              ];
              name = "dots";
              env = {
                DIRENV_LOG_FORMAT = "";
                TACK_NIX_CONF_TOKENS = 1;
              };
              shellHook = ''
                ${config.pre-commit.installationScript}
              '';
            };
          };
      };
}
