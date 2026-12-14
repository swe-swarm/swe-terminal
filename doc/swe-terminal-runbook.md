# SWE Terminal research build and Copilot runbook

SWE SWARM maintains this independent fork for exploration, not production.
Use a Windows development account with no active upstream Dev deployment.
Work in the current checkout. Never remove an existing installation, trust a
certificate, upload diagnostics or publish a Store listing as part of a build.

## 1. Orient Copilot and establish the baseline

Open the repository root in an editor with GitHub Copilot enabled. Confirm
repository instructions are enabled and ask Copilot to identify the helper
that owns a tab and the confirmation path before proposing changes. Check the
answer against [AGENTS.md](../AGENTS.md), [WTA](../tools/wta/AGENTS.md) and
[repository instructions](../.github/copilot-instructions.md). Repository
settings, Copilot subscriptions and account permissions are separate from
source changes. For the runtime CLI, see [agent setup](installing-dependencies.md).

In PowerShell, start at the checkout root:

```powershell
$root = (git rev-parse --show-toplevel)
git status --short --branch
git rev-parse HEAD
$package = Join-Path $root 'src/cascadia/CascadiaPackage'
$identity = ([xml](Get-Content -Raw "$package/Package-Dev.appxmanifest")).Package.Identity
$identity | Select-Object Name, Publisher, Version
```

Record the revision, existing edits, architecture, identity and four-part
version. Preserve local changes. Use the checkout version; Plugin 1.0 is a
[design contract](specs/agent-plugin-1.0.md), not the MSIX version.

## 2. Review the rename in dependency order

| Checkpoint | Expected result | Decision if it differs |
| --- | --- | --- |
| Product and legal | SWE Terminal, published by SWE SWARM; upstream MIT notice retained | Correct branding, not upstream authorship or Windows API names. |
| Package and signing | Dev `SWETerminal`, Release `SWESwarm.SWETerminal`, subject `CN=SWE SWARM`, publisher ID `rjpbba99tt37e` | Stop before deploying. Match recipe, certificate, package family and installer. Do not change Microsoft framework publishers. |
| State and policy | Package-private `LocalState\SWETerminal` and `LocalCache\Local\SWETerminal`; ADMX/ADML under `Software\Policies\SWESwarm\SWETerminal` | Treat this as a separate identity. Back up settings and reapply required restrictions before starting the fork. Do not copy credentials or prior sessions. |
| Hook distribution | `swe-hooks@swe-local`; Claude, Codex and Copilot entries resolve inside their own CLI bundle | Verify both the nested directories and MSIX payload. Inventory old registrations before enabling hooks; avoid duplicate handlers. Do not delete another installation's plugins. |
| UI and help | Resource keys, placeholders, localized sentences and links agree with the fork | Check the About dialog and first-run help against the checkout; don't infer live Store availability from templates. |

## 3. Build in increments

Install the [Windows prerequisites](quick-start-local-dev.md) including Visual
Studio C++ and UWP workloads, the Windows SDK and Rust's Windows MSVC target.
Use an x64 developer shell. Stop at the first failed step; record the command,
exit code and first actionable diagnostic. Fix the prerequisite and repeat
that step before widening scope.

```powershell
$manifest = Join-Path $root 'tools/wta/Cargo.toml'
$target = 'x86_64-pc-windows-msvc'
cargo test --locked --target $target --manifest-path $manifest marketplace_sources_resolve_to_bundled_plugins
cargo build --locked --target $target --manifest-path $manifest
cargo test --locked --target $target --manifest-path $manifest
Get-FileHash "$root/tools/wta/target/$target/debug/wta.exe"
```

Then run the incremental Debug build from the same checkout. The hook bundle
is a static package asset: rebuilding Rust alone will not refresh it.

```powershell
Set-Location $root
cmd.exe /c "tools\razzle.cmd && bcz no_clean"
```

Inspect the generated recipe and payload before registration. Confirm the
WTA hash, `swe-hooks` tree, resource index, architecture, version and checkout
paths. Stop on a stale payload. For a separately signed test package follow
[installer guidance](building-installer.md); never commit a private key.

```powershell
$recipe = "$package/bin/x64/Debug/CascadiaPackage.build.appxrecipe"
& "$root/build/scripts/Invoke-SWETerminalDebugDeployment.ps1" -AppxRecipePath $recipe
Get-AppxPackage -Name SWETerminal | Select-Object PackageFamilyName, Version, InstallLocation
```

## 4. Exercise and reflect

Launch the registered Dev app. Check the publisher and About links. In a
disposable workspace select GitHub Copilot CLI and authenticate locally.
Open two tabs. Toggle the assistant twice, confirm history stays with its tab,
then decline a proposed command and verify neither shell received input.
Check one session event per turn. Capture actual UI evidence only on Windows.
If a registration conflicts, stop and inspect ownership; do not uninstall
another worktree. For each iteration record **expected → observed → decision
→ next check**, including blockers instead of marking unrun steps successful.

### Issue #1 execution record

| Observation | Decision and remaining evidence |
| --- | --- |
| Initial Linux checkout `6ede258` was clean. The Dev manifest reports `0.8.0.20`; the signing wrapper targeted an older build. | Read the version from the manifest. PowerShell returned `0.8.0.20`; Windows signing is unverified. |
| The fork had upstream installation links and a guide describing a committed signing key. | Use source builds, local keys and fork-owned URLs. The upstream MIT text compared byte-for-byte equal after the notice. |
| The Store name parser returned an object, not a Map. | Corrected the inspection and confirmed all 89 entries use the invariant brand. No Store operation was performed. |
| A link search mistook a PowerShell cast for Markdown. | Excluded fenced code. All 25 relative links checked in the README, Copilot instructions, runbook and proposal resolved. The example manifest parsed as JSON. |
| Package XML, marketplace paths, selector and skill Pester tests, and installer bootstrap tests were checked. Hook tests ran with a Windows platform override, not on Windows. | Keep native registration, live CLI and UI checks open. |
| English resource syntax and encoding passed before and after renaming. The WTA checks found localized spellings of the locked `AI` token, and pseudo-locale checks flagged English fallback text. | Preserve protected identifiers while translating the surrounding sentence. Recheck keys, placeholders, locks and pseudo-localization, not just file syntax. |
| Windows-target Cargo build, test and test-check reached missing `lib.exe`; `cmd.exe` and MSBuild were unavailable. Crate-wide formatting exposed pre-existing differences. Workflow generator access returned HTTP 403. | Resume on Windows with MSVC; verify generated workflow metadata separately. No release or successful Windows build is claimed. |

### PR tool inventory

This inventory covers issue #1. Names are listed once, not once per invocation.
**Runtime MCP commands: none.** No session tool, live provider, browser,
remote agent runtime or Store session was used. The following are Copilot
workspace tools, not MCP capabilities exposed by the terminal:

* Copilot orchestration: `skill` (`ensure-localization`), `task`, `write_agent`,
  `read_agent`, `vote_memory`, `multi_tool_use.parallel`.
* Repository operations: `view`, `glob`, `rg`, `bash`, `list_bash`, `read_bash`, `apply_patch`.
* Change delivery and checks: `runtime-tools-secret_scanning`,
  `engine-tools-report_progress`, `codeql_checker`.

Shell command inventory (grouped by purpose):

| Purpose | Commands |
| --- | --- |
| Scope and delivery | `git status`, `git branch`, `git rev-parse`, `git ls-files`, `git grep`, `git check-ignore`, `git mv`, `git diff`, `git add`, `git commit`, `git show`, `git log` |
| Inspection and bulk rename | `pwd`, `which`, `ls`, `file`, `realpath`, `rg`, `grep`, `cat`, `head`, `tail`, `cut`, `sort`, `uniq`, `wc`, `awk`, `sed`, `perl`, `xargs`, `xxd`, `cmp`, `rm` (generated test report) |
| Metadata and fixtures | `python` / `python3` (XML, JSON, YAML, publisher ID, links, `unittest`), `pwsh` (parser, manifest version, `Invoke-Pester`, localization checks), `node --check`, Node name-table and hook checks |
| Build and tooling | `rustup target list --installed`, `rustup target add`, `rustfmt`, `cargo fmt`, `cargo build`, `cargo test`, `cargo check --tests`, `gh aw` |

The Windows deployment commands above are follow-up steps, not executed MCP calls.
