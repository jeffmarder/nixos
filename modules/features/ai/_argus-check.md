Do a routine check-up of this machine. You're running unattended with read-only tools:
investigate, don't change anything.

Check:

1. Failed system and user services: `systemctl --failed`,
   `systemctl --user --failed`.
2. New errors since the last check: `journalctl -p err -b` and, if the last
   check was in an earlier boot, `journalctl -p err --since "<last check>"`.
   Ignore well-known harmless noise; mention only what matters.
3. Disk space: `df -h /` (warn above 85% full).
4. Automatic updates: `just update-status`; if an update was applied since
   the last check, read /var/lib/auto-upgrade/changes.txt and warnings.txt.
   Point out what matters for apps Jeff uses (major version jumps,
   removed/renamed things his config uses, new deprecation warnings). Skip
   routine minor bumps.
5. Backups: when Vorta last ran successfully (its log under ~/.cache/Vorta).
   Warn if older than 3 days.
6. The config repo: `git status`, unpushed commits (`git log @{u}..`),
   app-written config changes (`just drift`).
7. A tried change still active: if /var/lib/nixos-apply/tried exists and
   matches `readlink -f /run/current-system`, a change is being tried and
   will be lost at the next reboot unless applied.

Known issues: the "Open TODOs" list in README.md has the problems Jeff already
knows about. Don't report one again unless it got worse; then name the TODO.
Also compare with the previous report (path below, if any) and say "still" for
anything it already raised. You can't edit files here: list new problems worth
tracking under "Suggested TODOs" at the end, each written as a README TODO line
(`- [ ] host: what (seen <date>; what was tried)`).

Output format (exactly):

- First line: `STATUS: ok` if nothing needs Jeff's attention, otherwise
  `STATUS: attention: <one-line summary, max 100 characters>`.
- Then a short Markdown report: one section per area that has something to
  say, each finding with what it means and the suggested fix. End with a
  one-line "All clear" list of the areas that were fine. No preamble.
