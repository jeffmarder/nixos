{ pkgs, command }:

pkgs.runCommand "check-private-environment" {
  nativeBuildInputs = [ pkgs.age pkgs.sops ];
} ''
  export HOME="$TMPDIR/home"
  export XDG_CONFIG_HOME="$HOME/.config"
  umask 077
  mkdir -p "$XDG_CONFIG_HOME"/{personal,sops/age}
  keys="$XDG_CONFIG_HOME/sops/age/keys.txt"
  file="$XDG_CONFIG_HOME/personal/environment.enc.yaml"
  age-keygen -o "$keys"
  echo 'TEST_VALUE: "example with spaces"' > fixture.yaml
  sops encrypt --age "$(age-keygen -y "$keys")" fixture.yaml > "$file"

  unset TEST_VALUE
  ${command} 'test "$TEST_VALUE" = "example with spaces"'
  test -z "''${TEST_VALUE+x}"

  mv "$keys" "$keys.offline"
  if ${command} 'touch unexpected'; then
    exit 1
  fi
  test ! -e unexpected
  touch "$out"
''
