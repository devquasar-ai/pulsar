# Pulsar

![Pulsar — a local-first agent harness for your terminal](assets/pulsar-announcement.png)

**A local-first agent harness for your terminal.**

Pulsar runs on the models and compute you already have: a small model on
this laptop for quick work, a bigger one on your server for the hard parts —
and only the endpoints you give it.

It is built to work unattended. It plans its own steps, keeps a todo list
you can follow, and makes its own decisions while permission modes keep you
in control of anything destructive.

Every running Pulsar is itself an MCP server — agents can find each other and
talk: hand off tasks, share what they found, and work as a small fleet across
machines.

Works with any OpenAI-compatible endpoint (LM Studio, Ollama, vLLM, LiteLLM,
a remote gateway, …). With no endpoint configured it runs on a built-in mock
model so you can try the interface offline.

> Preview build — this introduction and the docs are still being refined.

## Install

Requirements: **Node.js 22+** and `curl` or `wget` (macOS or Linux).

```bash
curl -fsSL https://raw.githubusercontent.com/devquasar-ai/pulsar/main/install.sh | bash
```

The installer downloads the compiled build, verifies its SHA-256, installs it
under `~/.local/share/pulsar/`, and puts a `pulsar` launcher on your PATH.

**Experimental channel** (newer, rougher — installed side by side as `pulsar-next`):

```bash
curl -fsSL https://raw.githubusercontent.com/devquasar-ai/pulsar/main/install.sh | bash -s -- --channel next
```

Other installer options: `--from-file <tarball>`, `--bin-dir <dir>`,
`--no-animation` / `--quick` (static intro), `--no-intro`, `--uninstall`,
`--help`.

## Quick start

```bash
# 1. Point it at a model endpoint (or declare endpoints in ~/.pulsar/settings.json)
export PULSAR_BASE_URL="http://localhost:1234/v1"   # e.g. LM Studio
export PULSAR_API_KEY="..."                          # if your endpoint needs one
export PULSAR_MODEL="qwen/qwen3.8-27b"

# 2. Check the setup (optional but recommended)
pulsar --doctor

# 3. Start a session
pulsar
```

`pulsar --doctor` (or `pulsar doctor`) checks the settings cascade, probes each
endpoint's `/models`, shows the resolved model and prints the exact next step
when something is missing.

Useful flags:

| Flag | What it does |
|---|---|
| `pulsar --doctor` | Setup check: settings, endpoints (reachable + models), model, env, next steps |
| `pulsar --safe-auto` | Unattended: plans and works end-to-end; destructive commands are deferred and logged |
| `pulsar --full-auto` | Unattended with destructive commands executed (flagged + logged) |
| `pulsar --serve` | Headless HTTP MCP server — other agents/tools drive this session over MCP |
| `pulsar --mcp-stdio` | MCP server over stdio (spawn-link) |
| `pulsar --resume` | Continue an existing session in place |
| `pulsar --version` | Print the version and exit |
| `pulsar --help` | All options |

In the session, `/help` lists the commands (`/model`, `/endpoint`, `/resources`,
`/resource-aware`, `/resource-analytics`, `/rewind`, `/autonomy`, `/compact`,
`/doctor`, …); `/help <question>` asks a built-in Pulsar help worker about
Pulsar's own settings/features and can configure it for you. See
[QUICKSTART.md](QUICKSTART.md) for a guided tour.

### Long tasks and the tool-round budget

Each user turn gets a budget of tool rounds (one round = one model call that may
run tools). The default is **40**. When it runs out, Pulsar stops the loop, makes
one final call for a wrap-up report, and tells you what happened.

- **Continue:** type `continue` to give the turn a fresh budget.
- **Raise it:** set `maxToolCallIterations` in `~/.pulsar/settings.json` (user)
  or `.pulsar/settings.json` (project), e.g. `{ "maxToolCallIterations": 120 }`.
- **Unattended long tasks:** in `--safe-auto` / `--full-auto` (or `/away`),
  Pulsar renews the budget automatically while todos are being completed, so a
  long task can run across several legs without you typing anything.
- **Per-turn hard cap:** `toolRoundHardCap` (default 400, `-1` = unlimited)
  bounds all renewals combined; when it is reached the turn ends and reports.

`/config` shows the effective `maxToolCallIterations` and `toolRoundHardCap`.

### Resource-aware admission control (off by default)

By default Pulsar is greedy: every request goes to the endpoint immediately.
With resource-aware on, Pulsar gates its OWN traffic per endpoint — it never
tries to account for other clients and never polls the server:

```json
{ "resourceAware": { "enabled": true, "subagentFloor": 2, "maxInFlight": 3 } }
```

or launch with `pulsar --resource-aware`, or toggle in-session with
`/resource-aware on|off`.

- `maxInFlight` — own in-flight cap per endpoint (default `1 + subagentFloor`);
  one slot is reserved for interactive/foreground work, which is served first.
- `subagentFloor` — background/subagent requests always allowed in flight
  (default **2**), even while the endpoint is flooded — subagent work is never
  starved. Above the floor, background requests start only while the observed
  KPI (TTFT and tokens/sec against the endpoint's own baseline) is healthy.
- Compaction always runs immediately (it bypasses the gate).
- `/resource-aware` shows the live state; `/resource-analytics` shows the
  session's own-traffic report (requests, queue waits, TTFT, tokens/sec).

### Subagent routing (off by default)

Subagents (`task` calls) can be routed to candidate models per task class —
the main conversation and the helpers always stay on the session model:

```json
{ "subagentRouting": {
    "enabled": true,
    "classes": {
      "light": ["mac/qwen/qwen3.8-27b", "qwen4/qwen4-35b-a3b"],
      "code":  ["qwen4/qwen4-35b-a3b", "spark/dsv41-flash"]
    },
    "defaultClass": "code"
} }
```

The model declares the class on the task call (`class: "light"`); without one
`defaultClass` applies; with neither nothing is routed. A candidate is skipped
when its endpoint is disabled, down or does not serve the model — or, with
resource-aware on, when the endpoint is congested. The choice is sticky for
the child's run; when no candidate is available the child falls back to the
session model.

## What makes it different

- **Local-first** — your endpoints, your models, your data. Small local models
  for light work, larger remote ones for the hard parts; nothing is forced to
  a cloud provider.
- **Works inside Herdr** — inside a [Herdr](https://herdr.dev) pane Pulsar
  reports its own state (working / idle / blocked), its live session and a
  resume command, so Herdr can restore the session after a server restart;
  quitting releases the pane.
- **Autonomous with control** — unattended runs with a todo list the supervisor
  can follow, permission modes from ask-everything to full-auto, and every
  on-behalf-of decision documented.
- **Inherently an MCP** — every session can serve itself over MCP
  (`pulsar --serve`, `pulsar --mcp-stdio`, or `/mcp-serve on` inside a running
  session), so agents can spawn, supervise, and talk to each other:
  `send_message`, `get_status`, `get_todos`, `get_transcript`, `pulsar_peers`
  for peer-to-peer handoffs.

## Pulsar as an MCP server — and how it differs from a subagent

Every running Pulsar session is itself an MCP server. Expose it over HTTP with
`pulsar --serve` (headless — prints `MCP_URL=…`), over stdio with
`pulsar --mcp-stdio`, or turn serving on inside a running session with
`/mcp-serve on`. Any MCP-capable client — another Pulsar, an IDE agent, your own
script — can then drive that session with `send_message`, `get_status`,
`get_todos`, `get_transcript`, `get_result`, `run_command` and `cancel_turn`.

**How this differs from a subagent.** A subagent (the `task` tool) is spawned
*by* the current session, runs inside its process, inherits its model and
settings, and returns a report when it finishes — ideal for parallelizing or
isolating a subtask inside one session. An MCP-served Pulsar is a **full
independent session**: its own workspace, conversation history, settings,
permission mode, model and budget. It keeps working across turns, outlives its
caller, and can be controlled by any harness — so another agent harness can use
Pulsar as a **worker**: hand it a task, poll its progress, steer it mid-turn,
collect the result — instead of implementing its own agent loop.

**Peers: sessions talking to each other.** Multiple Pulsar sessions can find
each other through the `pulsar_peers` tool — the local `~/.pulsar/instances`
registry plus `PULSAR_PEERS` for containers or remote machines. When your
sessions work on different things but their paths cross (one is editing the
frontend, another the billing service), you don't need to pull the other work
into your session: ask your agent to find the Pulsar session working on that
area and ask it directly — a question, or a task handoff — and the answer comes
back from the context that actually did the work. No copy-paste, no context
pollution, no second agent re-reading the whole codebase.

## Running inside Herdr

Pulsar implements [Herdr](https://herdr.dev)'s agent-supported protocol, so
inside a [Herdr](https://github.com/herdrdev/herdr) pane it reports its own
state without any configuration:

- **State** — `working` while the model or a tool is running (and during
  retries), `blocked` while Pulsar waits on you (an approval prompt or a
  question, with the prompt text as the message), `idle` when ready.
- **Resume** — the live session id is reported with the state, so after a
  Herdr server restart the pane restores the same session
  (`pulsar --resume <id>`; the launcher name is taken from `PULSAR_LAUNCHER`
  or `PULSAR_HERDR_COMMAND`).
- **Release** — quitting Pulsar (Ctrl+C twice, `/exit`) releases the pane so
  Herdr clears the agent name, state and resume command. Switching sessions
  inside Pulsar (`/resume`) re-reports the new session instead.

Outside Herdr nothing happens (the `HERDR_*` env vars are absent). Set
`PULSAR_HERDR=0` to turn reporting off inside Herdr.

## Environment variables

| Variable | What it does |
|---|---|
| `PULSAR_BASE_URL` | Primary OpenAI-compatible endpoint URL (e.g. `http://localhost:1234/v1`) |
| `PULSAR_API_KEY` | Bearer key for that endpoint (only if the server needs one) |
| `PULSAR_MODEL` | Default model id (`--model` > `PULSAR_MODEL` > settings `model`) |
| `PULSAR_MODELS` | Comma/space-separated model choices shown in the `/model` picker |
| `PULSAR_LM_ENDPOINTS` | Extra named endpoints as `name@url` pairs, comma-separated (`mac@http://localhost:1234/v1,server@https://…/v1`); used when settings declare no endpoints |
| `PULSAR_LM_ENDPOINT_MODELS` | Context-window pins per endpoint+model: `endpoint@model=ctx,model=ctx` (e.g. `mac@qwen/qwen3.8-27b=262144`) |
| `PULSAR_CONTEXT_WINDOW` | Override the context window in tokens (normally detected per endpoint/model) |
| `PULSAR_SEARXNG_URL` | SearXNG base URL for the `web_search` tool |
| `PULSAR_PEERS` | Env-declared peers for containers/remote fleets: `name=url[|TOKEN_ENV],…` |
| `PULSAR_ALLOW_MOCK` | `1` allows the built-in mock model in headless modes (`--serve`, `--mcp-stdio`) when no endpoint is configured |
| `PULSAR_MAX_TOKENS` | Max output tokens per response (default 32k) |
| `PULSAR_AUTOCOMPACT` / `PULSAR_AUTOCOMPACT_THRESHOLD` | Disable auto-compaction (`0`/`false`/`off`) / fraction of the window that triggers it (default 0.8) |
| `PULSAR_LM_IDLE_TIMEOUT_MS` | Idle-stream watchdog timeout (default 120000 ms) |
| `PULSAR_BROWSER_PATH` | Browser binary for the `screenshot` tool when Chrome/Chromium is not found automatically |
| `PULSAR_DEBUG` | `1` restores debug logs on stderr in headless modes |
| `PULSAR_HERDR` | `0` disables the Herdr integration inside a Herdr pane (auto-enabled when `HERDR_ENV=1`) |
| `PULSAR_HERDR_COMMAND` | Command name Herdr runs to restore a session (default: `PULSAR_LAUNCHER`, else `pulsar`) |
| `PULSAR_LAUNCHER` | Set by the installed launcher (`pulsar` / `pulsar-next`) — tells the session its own command name |

Installer variables: `PULSAR_INSTALL_ROOT` (default `~/.local/share/pulsar`),
`PULSAR_BIN_DIR`, `PULSAR_NO_ANIMATION=1` (static intro),
`PULSAR_INTRO_DURATION` (intro animation ms, default 2800),
`PULSAR_RELEASE_REPO` (default `devquasar-ai/pulsar`).

## Channels

| Channel | Launcher | Version | Notes |
|---|---|---|---|
| `stable` | `pulsar` | v0.127.2 | Tested baseline — adds resource-aware admission control (off by default), Herdr integration, tool-message fix, classifier usage, tool-round budget UX |
| `next` | `pulsar-next` | v0.129.1 | Experimental channel — new features land here first: agentic `/help <question>` (Pulsar help worker that can configure Pulsar for you), subagent routing + model/resource visibility, `/model` resource labels + everything in stable |

Both channels share `~/.pulsar` (settings, sessions, checkpoints).

## Feedback

Open an issue in this repository (or reply to whoever shared Pulsar with you).
Include the version from `pulsar --version` and, if you can, what you ran and
what you expected.

## License

Proprietary preview — see [LICENSE](LICENSE). Third-party open-source
components bundled with the build keep their own licenses.
