# One person, many environments and devices

The central distinction in this configuration is between three things.

- **What I want.** My preferences, where they apply and the compromises I accept.
- **What my hardware supports.** The facts and capabilities each device reports.
- **How my chosen software implements it.** The native settings and services that carry out my choices.

Each can change independently. When I replace a laptop, I keep my preferences. When I switch desktops, the hardware stays the same. When I change a shared preference, I expect each implementation to pick it up without editing either one.

Test those boundaries in both directions. Two machines can support inference while I enable it on only one. Two desktops on the same laptop can implement the same touchpad choice differently. A setting that goes unapplied can point to a gap in our implementation, a limitation of the software or missing hardware. Find out which before deciding what to do about it.

This work started at [jeffmarder/nixos at 73cfb46](https://github.com/jeffmarder/nixos/tree/73cfb467ae1fea86b3b7b3c6b9ba796aa5fda4f4). This brief records the decisions since then and the experiments still to run.

> Someone who knows NixOS should already know how to use this system.

## What I want

Once I have my desktop, terminal or development environment the way I like it, I want it to follow me to every device where I use it. I want Plasma to feel like my Plasma and GNOME to feel like my GNOME. Each should make the most of what it offers.

I should be able to read an environment's declaration and see my choices, the rules I use to adapt them and the exceptions I've made. Today I start in `environment.nix`. Adding a development utility should be a one-line edit.

## Preferences are shared by intent. Implementations are shared by capability.

Choosing the same software in two environments doesn't mean I want the same configuration. I should be able to share as much or as little as I want, from a single preference to an entire environment. Two settings can have the same value today and still change independently tomorrow.

Each environment should follow me to the devices where I use it and adapt to each one. Which environments I make available on a device and which one boots by default are deployment choices. Changing the default shouldn't change what any environment inherits.

## An environment should be reproducible enough to be disposable

I should be free to explore, modify, replace or discard an environment while retaining my personal data and the preferences I've chosen to preserve. Experimentation should help me discover those preferences. Declaration should make them reproducible.

I want to be able to distrohop on one NixOS installation. I could choose GNOME, COSMIC or Hyprland at boot, each with its own applications and writable home. I could even try two different sets of applications under Plasma. Each environment should be there as I left it when I come back. I should be able to throw any one of them away without disturbing the others.

The practical test is whether I can work on the same project all week across several desktops. When I return to Plasma, I want to see every edit I made to my work and none of the changes another desktop made to my settings. If I decide to keep a preference, the resulting declaration should work after I remove the experimental tooling.

The [Playground prototype](tests/playground/README.md) tested one private Plasma home in a VM. Multiple independent homes and access to shared files are still proposals. Start with an isolated GNOME home and read-only access to a directory of synthetic documents. Check alternate paths, indexing, backups and snapshot recovery before trusting the separation. Then test that edits to explicitly writable documents survive discard.

## Three questions for any preference

1. **When I change it, where else should that change follow me?** That's its scope. Keep the choice where those consumers share it. A setting can belong to one implementation and still follow me across every device.
2. **When I move to another device, what actually needs to change?** Usually nothing. Where I do want an adaptation, let me supply a function that chooses the value from the available context. I can write a rule once and reuse it.
3. **If I can't have what I want, what am I willing to accept instead?** Only use an alternative or omit a requested setting when I've allowed it. If a requirement can't be met, fail evaluation and tell me what I can change.

## Use the language

> The architecture should emerge from the composition of existing mechanisms. Introduce a new mechanism only when the existing ones cannot express what we need clearly.

Before adding an abstraction, ask **what can I express with it that ordinary Nix doesn't already express clearly?** If there's no convincing answer, leave it out.

I took this lesson from [my Gentoo setup](https://github.com/jeffmarder/portage/blob/main/gentoo-pattern.md). A [metapackage](https://github.com/jeffmarder/overlay#the-metapackage) and USE flags let me keep a program by adding a line to a file. I want that same ease here. Use the mechanisms that fit NixOS.

`environment.nix` is a module function. A setting can be a constant, an expression using `config`, or the result of calling a reusable function. The option declares the type of the result. Keep a choice exact by default and let it follow me everywhere in its scope. Only adapt it where I've said how.

A module should bring its own interface with it. Declare the options a module owns beside its implementation. Use an upstream option directly when it already says what I mean. Removing a module takes its declarations with it, so remove any assignments to those options at the same time. Keep shared facts and choices where their consumers can use them.

## How resolution should work

- Devices report facts and capabilities and own hardware-specific mechanisms. Policies describe my choices. Keep these inputs distinct, even when they happen to produce the same result today.
- Let a function use any combination of relevant inputs. I should be able to add a capability, policy or rule without teaching the resolver about a particular device, application or workflow. Prefer explicit choices. If I later want a calculation, I can write a function for it.
- Resolve each choice once for its consumers. An experiment can override what I ask for. It can't create missing hardware. Keep ordinary implementation settings simple and leave unrelated preferences alone.
- Distinguish a choice outside its scope, a deliberate exclusion, an authorized omission and an unsatisfied requirement. For example, declining a feature and asking for it on unsupported hardware are different decisions.
- Make the inputs and effective result inspectable with `nix eval`. For a compromise, show the request, the relevant fact, the outcome and why. Use warnings for authorized omissions and assertions for unmet requirements. Don't infer intent from a result.

Use the Nix module system for types, merging, priorities and conditional definitions wherever it suffices. Avoid a second configuration database, a custom recursive merger or a fixed menu of rules.

## What we've tried

We originally accepted a function as the option value and converted it in the option declaration. That required each option to opt in. Moving the expression into the module gives the same choices to ordinary typed options. The [font check](tests/default.nix) exercises literals, display and policy changes, overrides and invalid values. It also checks what Kitty and Ghostty receive.

## Cases the model must handle

Use these to test the general rules. Keep knowledge of these cases out of the resolver.

### Independent implementations and shared choices

Font size is a good first test. Kitty and Ghostty share `my.terminal.font.size`. Plasma uses `my.plasma.font.size`. Both are 11 today. Changing either must leave the other alone. Let GNOME choose its own interface fonts.

My current Plasma environment uses four virtual desktops in one row. I want to be able to try nine in a grid in another Plasma environment. Both can use Plasma Manager and share my Dolphin preferences. Changing the grid should leave the first environment alone. Changing a shared Dolphin preference should reach both. GNOME can keep its dynamic workspaces.

My preferred browser follows me everywhere. A display might warrant different scaling or a different font size. Preserve today's values until I choose an adjustment. Test adaptation with a hypothetical rule without making it my policy.

### Laptop settings

I make my choices in `environment.nix`. The laptop module owns the options, shared power services and charge-limit decision. Each desktop translates those choices into its own settings. Plasma owns the KDE input and PowerDevil keys. GNOME owns its dconf keys. Adding another desktop should leave `laptop.nix` alone.

I want an 80% charge limit on laptops. The Framework knows how to set it with `framework-tool`. On a laptop without a supported mechanism, omit that service, make the unmet request visible and keep the other power preferences. Keep touchpad identifiers and vendor-specific mechanisms with the device.

### Open question about software limits

The GNOME trial leaves my display scale unapplied. That's a gap in our implementation. It doesn't establish which scales GNOME can support. If this matters in use, check the desktop and display together before deciding what compromise I'd accept. Leaving a requested 170% scale alone and substituting 175% are separate choices. Neither is an agreed fallback. Leave scaling behavior unchanged for now.

### Workflows and deliberate exceptions

Group software by workflow. Add a switch when I actually make a choice.

- Development, productivity and media are part of my ordinary environment on all three targets. Include their modules directly unless you find a real exception. Keep Home Manager and system configuration for a workflow together.
- I normally play games and host VMs. I deliberately leave Steam and libvirt hosting out of the rehearsal guest. That choice stands even if it gains GPU passthrough and nested KVM. Keep guest integration, Podman and the rest of my development tools. The flake identifies the rehearsal target. The choices live in `environment.nix`. Leave the question of other VM roles open.
- Local inference is an explicit opt-in per machine. Enable it only on the Framework Desktop today. The Framework 13 is capable too. I expect to enable it there eventually with a small edit to `environment.nix`, leaving the device module and the other machines alone. Keep backend support separate from that decision. Keep inference independent of the workflows that use it. Keep Ollama on loopback without opening a firewall port and retain llama.cpp.
- Keep the existing identity, shell, editor and other preferences. Leave unrelated network, storage and security behavior alone. Don't turn this into a campaign to eliminate every boolean.

If I explicitly enable inference without support for the chosen backend, fail evaluation with an actionable explanation. For ambiguous cases preserve today's observed behavior and document the assumption.

## Use GNOME to test the design

1. Capture current behavior before refactoring. Keep the existing flake targets, Ghostty experiment and LTS fallback working.
2. Trace browser defaults, terminal selection, font sizes, touchpad behavior, power profiles and display scaling through the existing modules. Check what runs at login and during Home Manager activation, including the browser defaults in `modules/graphical.nix`. Keep common power services independent of the desktop and Framework charge control in the device module.
3. The `vm-gnome` trial changes only `my.graphical.environment`. Keep the shared browser, add clipboard history, tray icons and Blur my Shell, and shorten animations a little. Keep GNOME's dash and panel for now. An Ubuntu-style layout is a possibility to revisit after trying it.
4. Verify what actually happens when I open a link, launch a terminal from a shortcut, move between workspaces or use fractional scaling. Installing a terminal and making a shortcut launch it are separate checks. Document any compromise that affects what I asked for. Keep KRunner settings local to Plasma and avoid extensions solely to imitate Plasma.

## Acceptance checks

Evaluate all six combinations through tests or `extendModules`. Keep the three everyday configurations as the source of truth.

| Target | Expected under both Plasma and GNOME |
| --- | --- |
| Framework 13 | Laptop touchpad and power preferences, supported 80% charge limit, gaming and VM hosting, no local inference |
| Framework Desktop | Local inference, gaming and VM hosting, no laptop-only settings |
| QEMU guest | Guest integration, development tools and Podman, no Steam, libvirt host, local inference or laptop-only settings |

- Change the preferred browser and check the resulting defaults on both desktops across all three devices. Preserve unrelated URL handlers.
- Change the terminal font size and inspect the generated Kitty and Ghostty configurations. Check that desktop fonts stay put. Change the Plasma interface size and check that it follows Plasma across devices while GNOME and both terminals stay unchanged.
- Change a laptop preference and check that the other two targets stay unchanged.
- Opt the Framework 13 into inference in a test and check that the other targets keep their original selections. Separately test an explicit request with backend support removed and check the failure message.
- Exercise a capability change without changing the device type. For example, remove charge-limit support from a test laptop and show what happens to the requested 80% limit and unrelated settings.
- Check that switching desktops leaves one intended login setup, no stray Plasma display-scale service in GNOME and no unwanted desktop-specific activation. Keep shared applications available.
- Keep checking that core tools survive changes to individual workflows. Prefer checking that values propagate over repeating personal taste as constants.
- Run the applicable repository checks and build the two VM variants where feasible. Smoke-test Plasma → GNOME → Plasma in a disposable guest with the same home directory. Check for stale defaults and settings that prevent switching back. Record anything requiring physical hardware or left untested. Evaluation alone doesn't establish the desktop experience.

Deliver small reviewable changes, an updated README with a worked `nix eval` example and a short account of what GNOME exposed. Show one shared preference, one device compromise and one setting that deliberately stayed implementation-specific. Avoid changes to disk layout, live activation or installation as part of this work.
