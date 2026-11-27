# Role: documents, books, backups.
{ config, ... }:
{
  flake.modules.nixos.productivity.imports = with config.aspects.nixos; [
    office
    notes
    backup
  ];
}
