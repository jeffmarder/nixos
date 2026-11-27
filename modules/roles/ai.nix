# Role: AI assistants. Hosts with a capable GPU add `local-llm` on top.
{ config, ... }:
{
  flake.modules.nixos.ai.imports = with config.aspects.nixos; [
    assistants
  ];
}
