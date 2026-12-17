{ writeShellApplication, coreutils, netcat-openbsd }:

writeShellApplication {
  name = "wait-for-repo";
  runtimeInputs = [ coreutils netcat-openbsd ];
  text = builtins.readFile ./wait-for-repo.sh;
}
