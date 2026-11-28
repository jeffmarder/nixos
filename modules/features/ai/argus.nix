# Argus: automatic check-ups of this machine, and passwordless try/apply.
#
#   argus check [--force]     run a check-up now (the timer runs it daily)
#   argus last                show the latest report
#   argus review [report]     open the agent in ~/nixos with a report to work through
#
# Check-ups run daily (and after a boot that applied an update), headless and
# read-only, write a report to ~/.local/state/argus/reports and notify only
# when something needs attention; clicking the notification runs
# `argus review` in kitty. Instructions: _argus-check.md. Known issues come
# from README.md's Open TODOs.
#
# Help with the machine itself needs no launcher: start your agent in ~/nixos.
# CLAUDE.md ("Helping with this machine") says how; .claude/settings.json holds
# Claude's permissions there.
#
# Passwordless try/apply: `systemctl start nixos-try` activates ~/nixos until
# the next reboot, `nixos-apply` makes it permanent, `nixos-revert` undoes a
# try, `nixos-rollback` goes to the previous generation. A polkit rule lets
# `my.argus.users` start exactly these units without a password (when logged
# in locally). That's effectively "whoever can edit ~/nixos can change the
# system": no arbitrary root commands, every change is a git diff, logged in
# the journal and undoable from the boot menu. `just try|switch` use it too.
#
# Per host: import `argus` (the `personal` role does). Per user:
# `my.argus.users` (default: the host's admins). Check-up agent:
# `my.argus.harness` = "claude" (default), "codex" or "opencode"; optional
# `my.argus.model`. Uses that tool's own login.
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
      units = [
        "nixos-try.service"
        "nixos-apply.service"
        "nixos-revert.service"
        "nixos-rollback.service"
      ];
      rebuildService = description: script: {
        inherit description script;
        # These units run switch-to-configuration themselves: if a switch
        # restarted them (their unit text changes with every nixpkgs update),
        # it would kill itself halfway through.
        restartIfChanged = false;
        unitConfig.ConditionPathExists = "${flakePath}/flake.nix";
        path = [
          pkgs.coreutils
          config.nix.package
          config.my.nixosFromRepo # builds as the repo's owner, activates as root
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
          description = "Users who get check-ups (and the passwordless try/apply) on this host.";
        };
        harness = lib.mkOption {
          type = lib.types.enum [
            "claude"
            "codex"
            "opencode"
          ];
          default = "claude";
          description = "Agent for check-ups and `argus review`: Claude Code, Codex or OpenCode.";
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
          my.argus = { inherit (cfg) harness model; };
        });

        # Draft, then publish:
        #   nixos-try     activate ~/nixos until the next reboot (no boot entry)
        #   nixos-apply   make ~/nixos the system, now and on every boot
        #   nixos-revert  undo a try: back to the saved system
        # $STATE_DIRECTORY/tried holds the system being tried, if any (read by
        # the update notification, `sys` and the check-up).
        systemd.services.nixos-try = rebuildService "Try ~/nixos until the next reboot" ''
          set -o pipefail
          nixos-from-repo test 2>&1 | tee "$STATE_DIRECTORY/last.log"
          readlink -f /run/current-system > "$STATE_DIRECTORY/tried"
        '';
        systemd.services.nixos-apply = rebuildService "Switch the system to ~/nixos" ''
          set -o pipefail
          nixos-from-repo switch 2>&1 | tee "$STATE_DIRECTORY/last.log"
          rm -f "$STATE_DIRECTORY/tried"
        '';
        systemd.services.nixos-revert = rebuildService "Undo a tried change (back to the saved system)" ''
          /nix/var/nix/profiles/system/bin/switch-to-configuration test
          rm -f "$STATE_DIRECTORY/tried"
        '';
        systemd.services.nixos-rollback = {
          description = "Switch the system back to the previous generation";
          path = [ config.nix.package ];
          restartIfChanged = false; # see rebuildService
          serviceConfig.Type = "oneshot";
          script = ''
            nix-env --profile /nix/var/nix/profiles/system --rollback
            /nix/var/nix/profiles/system/bin/switch-to-configuration switch
          '';
        };

        security.polkit.extraConfig = ''
          // Agents / `just try|switch|revert|rollback`: start these units without a password.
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

      # What a check-up may run and read (read-only). Interactive Claude
      # sessions in ~/nixos use .claude/settings.json, which allows these too:
      # keep the two in step.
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
      readPaths = [
        "~/nixos/**"
        "//var/lib/auto-upgrade/**"
        "//var/lib/nixos-apply/**"
        "//run/current-system"
        "~/.local/state/argus/**"
        "~/.cache/Vorta/**"
        "//etc/**"
      ];
      secretPaths = [
        "~/.ssh/**"
        "~/.gnupg/**"
        "~/.config/sops/**"
        "**/.env"
      ];

      # Claude Code: --allowedTools / --disallowedTools for the check-up.
      claudeCheckAllow =
        map (c: "Bash(${c}:*)") readonlyCmds
        ++ map (p: "Read(${p})") readPaths
        ++ [
          "Grep"
          "Glob"
          "WebSearch"
          "WebFetch"
        ];
      claudeDeny = map (p: "Read(${p})") secretPaths;

      # OpenCode: a deny-by-default agent for the check-up.
      opencodeConfig = pkgs.writeText "argus-opencode.json" (
        builtins.toJSON {
          "$schema" = "https://opencode.ai/config.json";
          agent.argus-check = {
            description = "Argus check-up (read-only)";
            mode = "primary";
            permission = {
              edit = "deny";
              webfetch = "allow";
              read = {
                "*" = "allow";
              }
              // lib.genAttrs (map (p: lib.removePrefix "~/" (lib.removePrefix "**/" p)) secretPaths) (_: "deny");
              external_directory."*" = "deny";
              bash = {
                "*" = "deny";
              }
              // lib.genAttrs (map (c: "${c}*") readonlyCmds) (_: "allow");
            };
          }
          // lib.optionalAttrs (cfg.model != null) { inherit (cfg) model; };
        }
      );

      # The selected harness only: its package (nothing else gets installed).
      harnesses = {
        claude = "${agents.claude-code}/bin/claude";
        codex = "${agents.codex}/bin/codex";
        opencode = "${agents.opencode}/bin/opencode";
      };

      shellArray = name: list: "${name}=(${lib.escapeShellArgs list})";

      argus = pkgs.writeShellApplication {
        name = "argus";
        runtimeInputs = with pkgs; [
          coreutils
          findutils
          libnotify
          systemd
          less
          kitty
        ];
        text = ''
          self=$(readlink -f "$0") # this script, by store path (for units/kitty)
          harness="''${ARGUS_HARNESS:-${cfg.harness}}"
          bin="''${ARGUS_BIN:-${harnesses.${cfg.harness}}}"
          model="''${ARGUS_MODEL:-${toString cfg.model}}"
          repo="''${ARGUS_REPO:-${flakePath}}"
          state="''${XDG_STATE_HOME:-$HOME/.local/state}/argus"
          mkdir -p "$state/reports"
          ${shellArray "claude_check_allow" claudeCheckAllow}
          ${shellArray "claude_deny" claudeDeny}

          model_args() {
            [ -n "$model" ] || return 0
            case "$harness" in codex) a+=(-m "$model") ;; *) a+=(--model "$model") ;; esac
          }

          # One headless, read-only run in the repo: prompt in $1, report on stdout.
          headless() {
            local a=()
            model_args
            cd "$repo"
            case "$harness" in
              claude)
                "$bin" -p "$1" "''${a[@]}" --permission-mode dontAsk \
                  --allowedTools "''${claude_check_allow[@]}" --disallowedTools "''${claude_deny[@]}" \
                  --no-session-persistence ;;
              codex)
                "$bin" exec "''${a[@]}" -s read-only -c 'approval_policy="never"' "$1" ;;
              opencode)
                OPENCODE_CONFIG=${opencodeConfig} "$bin" run --agent argus-check "''${a[@]}" "$1" ;;
              *) echo "argus: unknown harness '$harness'" >&2; return 2 ;;
            esac
          }

          # The agent, interactive in the repo, with an opening message ($1).
          # Instructions come from the repo (CLAUDE.md / AGENTS.md).
          interactive() {
            local a=()
            model_args
            cd "$repo"
            case "$harness" in
              claude | codex) exec "$bin" "''${a[@]}" "$1" ;;
              opencode) exec "$bin" "''${a[@]}" --prompt "$1" ;;
              *) echo "argus: unknown harness '$harness'" >&2; exit 2 ;;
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
            if ! headless "$(cat ${./_argus-check.md})

          Context: host $(uname -n); now $(date '+%F %H:%M'); last check $([ "$last" -gt 0 ] && date -d "@$last" '+%F %H:%M' || echo never); previous report: ''${prev:-none}." \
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

          # A click on the button, or on the notification itself ("default"), opens it.
          notify() {
            local action
            action=$(timeout 12h notify-send --app-name=Argus --icon=help-browser --wait \
              --action=default="Look into it" --action=open="Look into it" \
              "Argus: check-up needs your attention" "$2" || true)
            case "$action" in
              default | open) exec kitty --title "Argus check-up" "$self" review "$1" ;;
            esac
          }

          case "''${1:-}" in
            check) shift; check "$@" ;;
            notify) notify "$2" "$3" ;;
            review)
              r="''${2:-$(latest)}"
              [ -n "$r" ] || { echo "No check-up reports yet: argus check --force" >&2; exit 1; }
              interactive "Here is the latest check-up report ($r):

          $(cat "$r")

          Walk me through what needs attention and offer to fix it." ;;
            last)
              r=$(latest); [ -n "$r" ] || { echo "No reports yet: argus check --force"; exit 0; }
              less -RFX "$r" ;;
            *) echo "usage: argus check [--force] | last | review [report]" >&2; exit 2 ;;
          esac
        '';
      };
    in
    {
      options.my.argus = {
        harness = lib.mkOption {
          type = lib.types.enum [
            "claude"
            "codex"
            "opencode"
          ];
          default = "claude";
        };
        model = lib.mkOption {
          type = lib.types.nullOr lib.types.str;
          default = null;
        };
      };

      config = {
        home.packages = [ argus ];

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
