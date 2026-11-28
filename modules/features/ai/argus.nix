# Argus: an AI sysadmin and tech support for this machine.
#
#   "Argus" in the app menu, or `argus`   ask for anything (help desk)
#   argus check [--force]                 run a check-up now
#   argus review [report]                 talk through a check-up report
#   argus last                            show the latest report
#   argus open                            open tickets (from the notebook)
#
# It works in ~/nixos: changes go through the repo (reviewable, revertible).
# Reading logs/services/the inventory and editing the repo need no approval;
# applying is passwordless but narrow (see below); commit/push/sudo ask first.
#
# Check-ups run daily (and after a boot that applied an update), headless and
# read-only, write a report to ~/.local/state/argus/reports and notify only
# when something needs attention. Instructions: _argus-role.md, _argus-check.md.
# Argus keeps a notebook per user, outside the repo: ~/Documents/Argus
# (`my.argus.notebookDir`; backed up by Vorta, sync it with Syncthing):
# notebook.md (preferences, open tickets, log; host-tagged), hosts/<host>.md.
#
# Passwordless try/apply: `systemctl start nixos-try` activates ~/nixos until
# the next reboot, `nixos-apply` makes it permanent, `nixos-revert` undoes a
# try, `nixos-rollback` goes to the previous generation. A polkit rule lets
# Argus's users start exactly these units without a password (when logged in
# locally). That's effectively "whoever can edit ~/nixos can change
# the system": no arbitrary root commands, every change is a git diff, logged
# in the journal and undoable from the boot menu. `just switch` uses it too.
#
# Per host: import `argus` (the `personal` role does). Per user:
# `my.argus.users` (default: the host's admins). Harness: `my.argus.harness`
# = "claude" (default) or "opencode", optional `my.argus.model`. Autonomy:
# `my.argus.autonomy` = "auto" (default; Claude Code auto mode) or "careful". Uses that
# tool's own login (run `argus` once on a new machine and sign in).
{ config, inputs, ... }:
let
  top = config;
  inherit (config.my) flakePath;
in
{
  flake.modules.nixos.argus =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.argus;
      host = config.networking.hostName;
      units = [
        "nixos-try.service"
        "nixos-apply.service"
        "nixos-revert.service"
        "nixos-rollback.service"
      ];
      rebuildService = description: script: {
        inherit description script;
        unitConfig.ConditionPathExists = "${flakePath}/flake.nix";
        path = [
          pkgs.coreutils
          config.nix.package
          config.system.build.nixos-rebuild
        ];
        environment.HOME = "/root";
        serviceConfig = {
          Type = "oneshot";
          StateDirectory = "nixos-apply";
        };
      };
    in
    {
      options.my.argus = {
        users = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = lib.attrNames (lib.filterAttrs (_: u: u.admin) config.my.users);
          defaultText = "the host's admin users";
          description = "Users who get Argus (and the passwordless apply) on this host.";
        };
        harness = lib.mkOption {
          type = lib.types.enum [
            "claude"
            "opencode"
          ];
          default = "claude";
          description = "Agent harness: Claude Code or OpenCode.";
        };
        autonomy = lib.mkOption {
          type = lib.types.enum [
            "auto"
            "careful"
          ];
          default = "auto";
          description = ''
            Help desk permissions. "auto": Claude Code's auto mode (it approves
            actions it judges safe); OpenCode allows commands by default. Both
            still always ask for the `askCmds` list and never read secrets.
            "careful": only the pre-approved read/verify commands run without
            asking. Check-ups are read-only either way.
          '';
        };
        model = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
          example = "openai/gpt-5";
          description = "Model override (Claude Code: e.g. \"opus\"; OpenCode: \"provider/model\").";
        };
      };

      config = {
        assertions = map (u: {
          assertion = config.my.users ? ${u};
          message = "my.argus.users: no user `${u}` on this host.";
        }) cfg.users;

        home-manager.users = lib.genAttrs cfg.users (_: {
          imports = [ top.aspects.homeManager.argus ];
          my.argus = { inherit (cfg) harness model autonomy; };
        });

        # Draft, then publish:
        #   nixos-try     activate ~/nixos until the next reboot (no boot entry)
        #   nixos-apply   make ~/nixos the system, now and on every boot
        #   nixos-revert  undo a try: back to the saved system
        # $STATE_DIRECTORY/tried holds the system being tried, if any (read by
        # the update notification, `sys` and Argus).
        systemd.services.nixos-try = rebuildService "Try ~/nixos until the next reboot" ''
          set -o pipefail
          cd ${flakePath}
          nixos-rebuild test --flake "${flakePath}#${host}" 2>&1 | tee "$STATE_DIRECTORY/last.log"
          readlink -f /run/current-system > "$STATE_DIRECTORY/tried"
        '';
        systemd.services.nixos-apply = rebuildService "Switch the system to ~/nixos" ''
          set -o pipefail
          cd ${flakePath}
          nixos-rebuild switch --flake "${flakePath}#${host}" 2>&1 | tee "$STATE_DIRECTORY/last.log"
          rm -f "$STATE_DIRECTORY/tried"
        '';
        systemd.services.nixos-revert = rebuildService "Undo a tried change (back to the saved system)" ''
          /nix/var/nix/profiles/system/bin/switch-to-configuration test
          rm -f "$STATE_DIRECTORY/tried"
        '';
        systemd.services.nixos-rollback = {
          description = "Switch the system back to the previous generation";
          path = [ config.system.build.nixos-rebuild ];
          serviceConfig.Type = "oneshot";
          script = "nixos-rebuild switch --rollback";
        };

        security.polkit.extraConfig = ''
          // Argus / `just try|switch|revert|rollback`: start these units without a password.
          polkit.addRule(function (action, subject) {
            if (action.id == "org.freedesktop.systemd1.manage-units" &&
                ${builtins.toJSON units}.indexOf(action.lookup("unit")) >= 0 &&
                action.lookup("verb") == "start" &&
                subject.local && subject.active &&
                ${builtins.toJSON cfg.users}.indexOf(subject.user) >= 0) {
              return polkit.Result.YES;
            }
          });
        '';
      };
    };

  flake.modules.homeManager.argus =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.my.argus;
      agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
      notebook = cfg.notebookDir;
      role =
        builtins.readFile ./_argus-role.md + "\nYour notebook directory (ARGUS_NOTEBOOK): ${notebook}\n";
      roleFile = pkgs.writeText "argus-role.md" role;

      # One list of command prefixes, turned into each harness's rules.
      readonlyCmds = [
        "journalctl"
        "systemctl status"
        "systemctl --failed"
        "systemctl --user status"
        "systemctl --user --failed"
        "systemctl list-timers"
        "systemctl --user list-timers"
        "systemctl is-failed"
        "systemctl show"
        "df"
        "findmnt"
        "free"
        "uptime"
        "nixos-version"
        "uname"
        "ls"
        "head"
        "tail"
        "grep"
        "wc"
        "sort"
        "uniq"
        "date"
        "flatpak list"
        "nvd"
        "git status"
        "git log"
        "git diff"
        "git show"
        "just show"
        "just aspects"
        "just has"
        "just why"
        "just compare"
        "just drift"
        "just update-status"
        "just search"
        "nix eval"
        "nix flake metadata"
      ];
      helpdeskCmds = [
        "nix flake check"
        "nix fmt"
        "nix build"
        "just diff"
        "just check"
        "just fmt"
        "systemctl start nixos-try"
        "systemctl start nixos-apply"
        "systemctl start nixos-revert"
        "systemctl start nixos-rollback"
      ];
      # Always ask, whatever the autonomy (both harnesses).
      askCmds = [
        "git commit"
        "git push"
        "git reset --hard"
        "sudo"
        "run0"
        "rm -rf"
      ];
      readPaths = [
        "~/nixos/**"
        "//var/lib/auto-upgrade/**"
        "//var/lib/nixos-apply/**"
        "//run/current-system"
        "~/.local/state/argus/**"
        "~/.cache/Vorta/**"
        "//etc/**"
        "/${notebook}/**" # absolute: Claude Code wants //path
      ];
      secretPaths = [
        "~/.ssh/**"
        "~/.gnupg/**"
        "~/.config/sops/**"
        "**/.env"
      ];

      claudeAllow =
        cmds:
        map (c: "Bash(${c}:*)") cmds
        ++ map (p: "Read(${p})") readPaths
        ++ [
          "Grep"
          "Glob"
          "WebSearch"
          "WebFetch"
        ];
      claudeDeny = map (p: "Read(${p})") secretPaths;
      # Help desk permissions as a settings file (allow/ask/deny).
      claudeHelpdeskSettings = pkgs.writeText "argus-claude-settings.json" (
        builtins.toJSON {
          permissions = {
            allow = claudeAllow (readonlyCmds ++ helpdeskCmds);
            ask = map (c: "Bash(${c}:*)") askCmds;
            deny = claudeDeny;
          };
        }
      );

      # OpenCode: same rules as agent permissions (globs on the command line).
      ocBash =
        default: cmds:
        {
          "*" = default;
        }
        // lib.genAttrs (map (c: "${c}*") cmds) (_: "allow")
        // lib.genAttrs (map (c: "${c}*") askCmds) (_: if default == "deny" then "deny" else "ask");
      ocRead = {
        "*" = "allow";
      }
      // lib.genAttrs (map (p: lib.removePrefix "~/" (lib.removePrefix "**/" p)) secretPaths) (_: "deny");
      opencodeConfig = pkgs.writeText "argus-opencode.json" (
        builtins.toJSON {
          "$schema" = "https://opencode.ai/config.json";
          agent = {
            argus = {
              description = "Argus, the AI sysadmin (help desk)";
              mode = "primary";
              prompt = role;
              permission = {
                edit = "allow";
                webfetch = "allow";
                read = ocRead;
                external_directory = {
                  "*" = "ask";
                  "${notebook}/**" = "allow";
                };
                bash = ocBash (if cfg.autonomy == "auto" then "allow" else "ask") (readonlyCmds ++ helpdeskCmds);
              };
            }
            // lib.optionalAttrs (cfg.model != null) { inherit (cfg) model; };
            argus-check = {
              description = "Argus check-up (read-only)";
              mode = "primary";
              prompt = role;
              permission = {
                edit = "deny";
                webfetch = "allow";
                read = ocRead;
                external_directory = {
                  "*" = "deny";
                  "${notebook}/**" = "allow";
                };
                bash = ocBash "deny" readonlyCmds;
              };
            }
            // lib.optionalAttrs (cfg.model != null) { inherit (cfg) model; };
          };
        }
      );

      shellArray = name: list: "${name}=(${lib.escapeShellArgs list})";

      argus = pkgs.writeShellApplication {
        name = "argus";
        runtimeInputs = with pkgs; [
          coreutils
          findutils
          gnugrep
          libnotify
          systemd
          less
          kitty
          gawk
        ];
        text = ''
          self=$(readlink -f "$0") # this script, by store path (for units/kitty)
          harness="''${ARGUS_HARNESS:-${cfg.harness}}"
          model="''${ARGUS_MODEL:-${toString cfg.model}}"
          repo="''${ARGUS_REPO:-${flakePath}}"
          claude="''${ARGUS_CLAUDE:-${agents.claude-code}/bin/claude}"
          opencode="''${ARGUS_OPENCODE:-${agents.opencode}/bin/opencode}"
          state="''${XDG_STATE_HOME:-$HOME/.local/state}/argus"
          mkdir -p "$state/reports"
          export OPENCODE_CONFIG=${opencodeConfig}
          role=$(cat ${roleFile})
          # The notebook follows the user across machines (synced, backed up).
          export ARGUS_NOTEBOOK="''${ARGUS_NOTEBOOK:-${notebook}}"
          mkdir -p "$ARGUS_NOTEBOOK/hosts"
          [ -f "$ARGUS_NOTEBOOK/notebook.md" ] || install -m 644 ${./_argus-notebook.md} "$ARGUS_NOTEBOOK/notebook.md"
          permission_mode=${if cfg.autonomy == "auto" then "auto" else "acceptEdits"}
          ${shellArray "claude_check_allow" (claudeAllow readonlyCmds)}
          ${shellArray "claude_deny" claudeDeny}

          # Help desk, with an optional opening message ($1).
          interactive() {
            cd "$repo"
            local m=()
            case "$harness" in
              claude)
                [ -n "$model" ] && m=(--model "$model")
                # The opening message goes first: the tool lists are variadic.
                exec "$claude" "$@" --name Argus "''${m[@]}" --append-system-prompt "$role" \
                  --add-dir "$ARGUS_NOTEBOOK" --permission-mode "$permission_mode" \
                  --settings ${claudeHelpdeskSettings} ;;
              opencode)
                [ -n "$model" ] && m=(--model "$model")
                if [ $# -gt 0 ]; then
                  exec "$opencode" --agent argus "''${m[@]}" --prompt "$1"
                else
                  exec "$opencode" --agent argus "''${m[@]}"
                fi ;;
              *) echo "argus: unknown harness '$harness'" >&2; exit 2 ;;
            esac
          }

          # One headless, read-only run: prompt in $1, report on stdout.
          headless() {
            local m=()
            case "$harness" in
              claude)
                [ -n "$model" ] && m=(--model "$model")
                "$claude" -p "$1" "''${m[@]}" --append-system-prompt "$role" --permission-mode dontAsk \
                  --allowedTools "''${claude_check_allow[@]}" --disallowedTools "''${claude_deny[@]}" \
                  --no-session-persistence ;;
              opencode)
                [ -n "$model" ] && m=(--model "$model")
                "$opencode" run --agent argus-check "''${m[@]}" "$1" ;;
            esac
          }

          latest() { find "$state/reports" -name '*.md' -printf '%T@ %p\n' | sort -rn | head -1 | cut -d' ' -f2-; }

          check() {
            local now last updated report prev status summary
            now=$(date +%s)
            last=$(cat "$state/last-check" 2>/dev/null || echo 0)
            updated=$(date -d "$(cat /var/lib/auto-upgrade/last-success 2>/dev/null || echo @0)" +%s)
            # Daily, or sooner if an update was applied since the last check.
            if [ "''${1:-}" != "--force" ] && [ $((now - last)) -lt 72000 ] && [ "$updated" -le "$last" ]; then
              exit 0
            fi
            prev=$(latest)
            report="$state/reports/$(date +%F-%H%M).md"
            cd "$repo"
            if ! headless "$(cat ${./_argus-check.md})

          Context: host $(uname -n); notebook directory $ARGUS_NOTEBOOK; now $(date '+%F %H:%M'); last check $([ "$last" -gt 0 ] && date -d "@$last" '+%F %H:%M' || echo never); previous report: ''${prev:-none}." \
              >"$report.tmp" 2>"$state/last-error.log"; then
              rm -f "$report.tmp"
              echo "argus: check-up didn't run (offline or not signed in?): see $state/last-error.log" >&2
              exit 0
            fi
            mv "$report.tmp" "$report"
            echo "$now" > "$state/last-check"

            status=$(head -1 "$report")
            case "$status" in
              "STATUS: attention"*)
                summary=''${status#STATUS: attention}; summary=''${summary#: }
                # The notification waits for a click in its own unit, so the
                # check-up itself finishes right away.
                systemd-run --user --collect --quiet "$self" notify "$report" "$summary" || true ;;
            esac
          }

          notify() {
            local action
            action=$(timeout 12h notify-send --app-name=Argus --icon=help-browser --wait \
              --action=open="Talk to Argus" "Argus: needs your attention" "$2" || true)
            if [ "$action" = open ]; then
              exec kitty --title Argus "$self" review "$1"
            fi
          }

          case "''${1:-}" in
            "") interactive ;;
            check) shift; check "$@" ;;
            notify) notify "$2" "$3" ;;
            review)
              r="''${2:-$(latest)}"
              [ -n "$r" ] || { echo "No check-up reports yet: argus check --force" >&2; exit 1; }
              interactive "Here is my latest check-up report ($r):

          $(cat "$r")

          Walk me through what needs attention and offer to fix it." ;;
            last)
              r=$(latest); [ -n "$r" ] || { echo "No reports yet: argus check --force"; exit 0; }
              less -RFX "$r" ;;
            open)
              nb="$ARGUS_NOTEBOOK/notebook.md"
              # Tickets only: "- #N ..." lines and their indented continuations,
              # skipping <!-- comments --> (the template's format notes).
              awk '/<!--/ { c = 1 } c { if (/-->/) c = 0; next }
                   /^## Open/ { f = 1; next } /^## / { f = 0 }
                   f && /^- #/ { t = 1; print; next }
                   f && t && /^  +[^ ]/ { print; next } { t = 0 }' "$nb" | grep . || echo "No open tickets." ;;
            *) echo "usage: argus [check [--force] | review [report] | last | open]" >&2; exit 2 ;;
          esac
        '';
      };
    in
    {
      options.my.argus = {
        harness = lib.mkOption {
          type = lib.types.enum [
            "claude"
            "opencode"
          ];
          default = "claude";
        };
        model = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
        };
        autonomy = lib.mkOption {
          type = lib.types.enum [
            "auto"
            "careful"
          ];
          default = "auto";
        };
        notebookDir = lib.mkOption {
          type = lib.types.str;
          default = "${config.home.homeDirectory}/Documents/Argus";
          description = "Argus's notebook (per user; sync it between machines with Syncthing).";
        };
      };

      config = {
        home.packages = [
          argus
          (pkgs.makeDesktopItem {
            name = "argus";
            desktopName = "Argus";
            genericName = "AI sysadmin";
            comment = "Ask Argus, your AI sysadmin, about anything on this computer";
            exec = "kitty --title Argus argus";
            icon = "help-browser";
            categories = [ "System" ];
          })
        ];

        systemd.user.services.argus-check = {
          Unit.Description = "Argus check-up";
          Service = {
            Type = "oneshot";
            ExecStart = "${argus}/bin/argus check";
            Nice = 10;
          };
        };
        systemd.user.timers.argus-check = {
          Unit.Description = "Daily Argus check-up (and after updates)";
          Timer = {
            OnCalendar = "daily";
            RandomizedDelaySec = "1h";
            Persistent = true;
            OnStartupSec = "15min"; # catches the first boot after an update
          };
          Install.WantedBy = [ "timers.target" ];
        };
      };
    };
}
