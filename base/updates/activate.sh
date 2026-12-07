# Called by the serialized system services. A trial lasts for this boot.
action=${1:?missing action}
profile=/nix/var/nix/profiles/system
trial=/run/nixos-trial
install -d -m 0755 "$trial"

die() { echo "$*" >&2; exit 1; }

case "$action" in
  test|switch|boot)
    name=${2:?missing store basename}
    [[ "$name" =~ ^[0-9a-df-np-sv-z]{32}-nixos-system-[a-zA-Z0-9._+-]+$ ]] ||
      die "Invalid NixOS system store name: $name"
    target="/nix/store/$name"
    [[ "$(realpath -e "$target")" == "$target" && -x "$target/bin/switch-to-configuration" ]] ||
      die "Missing NixOS system: $target"
    [[ "$(cat "$target/etc/hostname")" == "$HOST_NAME" ]] ||
      die "This configuration belongs to a different host."
    nix-store --check-validity "$target"
    ;;
  revert|rollback) ;;
  *) die "Unknown activation action: $action" ;;
esac

case "$action" in
  test)
    [[ ! -e "$trial/before" ]] || die "A trial is open. Use just revert or just switch first."
    # Root the original closure before changing anything, including on failure.
    nix-store --realise "$(realpath -e /run/current-system)" --add-root "$trial/before" >/dev/null
    if ! "$target/bin/switch-to-configuration" test; then
      die "Trial activation failed. Run just revert to restore $(readlink "$trial/before")."
    fi
    ln -s "$target" "$trial/tried"
    ;;
  revert)
    [[ -e "$trial/before" ]] || die "There is no trial to revert."
    "$trial/before/bin/switch-to-configuration" test
    rm -f "$trial/tried" "$trial/before"
    ;;
  switch|boot|rollback)
    if [[ -e "$trial/before" ]]; then
      [[ "$action" == switch && "$(readlink "$trial/tried")" == "${target:-}" &&
        "$(realpath -e /run/current-system)" == "$target" ]] ||
        die "A trial is open. Revert it or switch to the exact tried system."
    fi
    previous=$(readlink "$profile")
    generation=${previous##*/}
    generation=${generation#system-}
    generation=${generation%-link}
    [[ "$generation" =~ ^[0-9]+$ ]] || die "Cannot identify previous generation from $previous."
    rolling_back=false
    rejected=$(realpath -e "$profile")
    if [[ "$action" == rollback ]]; then
      rolling_back=true
      nix-env --profile "$profile" --rollback
      target=$(realpath -e "$profile")
      action=switch
    else
      nix-env --profile "$profile" --set "$target"
    fi
    if ! "$target/bin/switch-to-configuration" "$action"; then
      echo "Activation failed. Restoring boot generation $generation." >&2
      nix-env --profile "$profile" --switch-generation "$generation"
      "$profile/bin/switch-to-configuration" boot || die "Bootloader recovery failed. Check the journal before rebooting."
      die "Previous boot target restored. Running services may need recovery. Check the journal or reboot."
    fi
    if [[ "$rolling_back" == true && -f /var/lib/auto-upgrade/last-stage ]]; then
      read -r revision staged < /var/lib/auto-upgrade/last-stage
      if [[ "$rejected" == "$staged" ]]; then
        echo "$revision" > /var/lib/auto-upgrade/held-revision
      fi
    fi
    if [[ "$action" == switch ]]; then rm -f "$trial/tried" "$trial/before"; fi
    ;;
esac
