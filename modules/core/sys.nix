# `sys`: a menu for this repo's `just` recipes, so nothing has to be remembered.
#
#   sys            status header + searchable menu (type to filter, esc quits)
#   sys switch     run a recipe directly, like `just switch`, from any folder
#   sys --list     print the menu entries
#
# The menu is read from the justfile itself (`just --dump`): a new recipe shows
# up automatically, under its [group(...)]. Arguments are asked for (hosts are
# picked from modules/hosts); output of the read-only "look" group is paged;
# recipes marked [confirm(...)] ask first. Colors match the starship prompt.
{ config, ... }:
let
  inherit (config.my) flakePath;
in
{
  flake.modules.nixos.core =
    { pkgs, ... }:
    let
      # gum with a steady (non-blinking) cursor in `gum filter`, which has no
      # option for it; `gum input` gets the same via GUM_INPUT_CURSOR_MODE below.
      # Used only by `sys`; the system's gum is untouched.
      gum = pkgs.gum.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          substituteInPlace filter/command.go --replace-fail \
            'styles.Blurred.Placeholder = o.PlaceholderStyle.ToLipgloss()' \
            'styles.Blurred.Placeholder = o.PlaceholderStyle.ToLipgloss(); styles.Cursor.Blink = false'
        '';
      });

      sys = pkgs.writeShellApplication {
        name = "sys";
        runtimeInputs = with pkgs; [
          gum # the patched one above
          jq
          just
          git
          less
          coreutils
          findutils
          gawk
          gnused # used by some recipes
          util-linux # `column`, used by some recipes
        ];
        text = ''
          export GUM_INPUT_CURSOR_MODE=static # no blinking cursor in text prompts
          flake="''${SYS_FLAKE:-${flakePath}}"
          if [ ! -f "$flake/justfile" ]; then
            echo "sys: no repo at $flake (clone it there first)" >&2
            exit 1
          fi
          J=(just --justfile "$flake/justfile" --working-directory "$flake")

          # Shortcut: `sys <recipe> [args]` runs it directly.
          if [ $# -gt 0 ] && [ "$1" != "--list" ]; then
            exec "''${J[@]}" "$@"
          fi

          groups='["look","change","argus","create","tools","encryption"]'
          orange='#d65d0e' yellow='#d79921' aqua='#689d6a' fg='#fbf1c7' dim='#928374' red='#cc241d'

          dump=$("''${J[@]}" --dump --dump-format json)
          names=$("''${J[@]}" --summary --unsorted)

          # One line per public recipe: "group<TAB>name<TAB>description",
          # groups in the order above, recipes in justfile order.
          entries() {
            jq -r --arg names "$names" --argjson groups "$groups" '
              .recipes as $r
              | [ $names | split(" ") | to_entries[]
                  | .key as $i | .value as $n | $r[$n]
                  | select(.private | not)
                  | { i: $i, name: $n, doc: (.doc // ""),
                      group: ([.attributes[] | objects | .group // empty][0] // "other") } ]
              | sort_by(. as $e | (($groups | index($e.group)) // 99), .i)
              | .[] | "\(.group)\t\(.name)\t\(.doc)"' <<<"$dump"
          }

          if [ "''${1:-}" = "--list" ]; then
            entries | awk -F'\t' '{ printf "%-11s %-18s %s\n", $1, $2, $3 }'
            exit 0
          fi

          hosts() { find "$flake/modules/hosts" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort; }

          header() {
            local host ver upd last changes ahead repo
            host=$(uname -n)
            ver=$(nixos-version 2>/dev/null || echo "not NixOS")
            local current tried
            current=$(readlink -f /run/current-system 2>/dev/null || true)
            tried=$(cat /var/lib/nixos-apply/tried 2>/dev/null || true)
            if [ -n "$tried" ] && [ "$current" = "$tried" ]; then
              upd=$(gum style --foreground "$yellow" "● trying a change until reboot: keep (switch) or undo (revert)")
            elif [ "$current" != "$(readlink -f /nix/var/nix/profiles/system 2>/dev/null)" ]; then
              upd=$(gum style --foreground "$orange" "● restart to finish updating")
            else
              upd=$(gum style --foreground "$aqua" "● up to date")
            fi
            last=$(cat /var/lib/auto-upgrade/last-success 2>/dev/null || true)
            [ -n "$last" ] && upd="$upd$(gum style --foreground "$dim" "  ·  last update $(date -d "$last" '+%b %-d, %H:%M')")"
            changes=$(git -C "$flake" status --porcelain 2>/dev/null | wc -l)
            ahead=$(git -C "$flake" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 0)
            repo="clean"
            [ "$changes" -gt 0 ] && repo="$changes uncommitted"
            [ "$ahead" -gt 0 ] && repo="$repo, $ahead unpushed"
            gum style --border rounded --border-foreground "$orange" --padding "0 2" --margin "1 0" \
              "$(gum style --bold --foreground "$yellow" "$host")  $(gum style --foreground "$dim" "NixOS $ver")" \
              "$upd" \
              "$(gum style --foreground "$fg" "repo: $repo")"
          }

          # Ask for each parameter of recipe $1; fills the global array ARGS.
          ask_args() {
            local recipe=$1 p name def kind v
            local -A got=()
            ARGS=()
            while IFS= read -r p; do
              [ -n "$p" ] || continue
              name=$(jq -r .name <<<"$p")
              kind=$(jq -r '.default | if type == "array" then "var:" + .[1] elif . == null then "none" else "str" end' <<<"$p")
              def=$(jq -r '.default | if type == "string" then . else "" end' <<<"$p")
              case "$name" in
                h | host | a | b)
                  local pre="$def" choices
                  [ "$kind" = "var:host" ] && pre=$(uname -n)
                  choices=$(hosts)
                  if [ "$kind" = "str" ] && [ -z "$def" ]; then
                    choices=$(printf 'all hosts\n%s' "$choices"); pre="all hosts"
                  fi
                  v=$(gum choose --header "$recipe: which host?$([ "$name" = b ] && echo ' (second)')" \
                        --selected "$pre" --cursor.foreground "$orange" <<<"$choices") || return 1
                  [ "$v" = "all hosts" ] && v="" ;;
                pin)
                  v=$(gum choose --header "Ask for a PIN at boot?" --cursor.foreground "$orange" "pin" "no pin") || return 1
                  [ "$v" = "no pin" ] && v="" ;;
                *)
                  [[ $kind == var:* ]] && def="''${got[''${kind#var:}]:-}"
                  v=$(gum input --header "$recipe: $name" --placeholder "$name" --value "$def" \
                        --cursor.foreground "$orange") || return 1 ;;
              esac
              got[$name]=$v
              ARGS+=("$v")
            done < <(jq -c --arg r "$recipe" '.recipes[$r].parameters[] | {name, default}' <<<"$dump")
          }

          while true; do
            clear
            header
            choice=$(entries | awk -F'\t' '{ printf "%-11s %-18s %s\n", $1, $2, $3 }' \
              | gum filter --height 20 --placeholder "type to search…   (esc quits)" \
                  --indicator "›" --indicator.foreground "$orange" \
                  --match.foreground "$yellow" --prompt.foreground "$orange") || exit 0
            group=$(awk '{ print $1 }' <<<"$choice")
            recipe=$(awk '{ print $2 }' <<<"$choice")
            ask_args "$recipe" || continue

            echo
            gum style --foreground "$dim" "\$ just $recipe ''${ARGS[*]}"
            rc=0
            if [ "$group" = look ]; then
              "''${J[@]}" "$recipe" "''${ARGS[@]}" 2>&1 | less -RFX || rc=$?
            else
              "''${J[@]}" "$recipe" "''${ARGS[@]}" || rc=$?
            fi
            echo
            if [ "$rc" -eq 0 ]; then
              gum style --foreground "$aqua" "✓ $recipe done"
            else
              gum style --foreground "$red" "✗ $recipe failed (exit $rc)"
            fi
            gum input --placeholder "enter: back to the menu" --prompt "" >/dev/null || exit 0
          done
        '';
      };
    in
    {
      environment.systemPackages = [
        sys
        pkgs.nixos-icons # the snowflake icon for the menu entry
      ];
    };
}
