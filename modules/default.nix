{
  flake.modules = {
    cfirefox = import ./firefox;
    virt = import ./virtualisation;
  };
}
