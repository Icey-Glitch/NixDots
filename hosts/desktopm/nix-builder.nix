# desktopm as a Nix remote builder for the nixvms fleet (2026-11-28).
#
# nixvms' updater-nix sends builds here whenever this machine is on
# (nixvms: modules/builder/client.nix `staticBuilders`, modules/updater),
# alongside the on-demand builder VM on m2pve. When it is off, the updater
# gives up after a 5 s connect timeout and uses the VM or builds itself.
#
# nix.sshServe adds the `nix-ssh` user with a forced `nix-daemon --stdio`
# (no shell, TTY or forwarding). Only updater-nix's host key may use it,
# the same identity it deploys the fleet with. `trusted` lets it copy in
# its own build inputs; the updater is already root on every VM.
{ ... }:
{
  nix.sshServe = {
    enable = true;
    protocol = "ssh-ng";
    write = true;
    trusted = true;
    keys = [
      # nixvms secrets/keys/updater.pub (root@updater-nix)
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINhPMI50Rlm25PD8bMAGTVH+/gYAOH01NASYBZii+R5z"
    ];
  };
}
