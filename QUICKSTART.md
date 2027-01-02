# Pulsar — quickstart

Pulsar is a local-first agent harness for your terminal.

## 1. Install

```bash
curl -fsSL https://raw.githubusercontent.com/devquasar-ai/pulsar/main/install.sh | bash
```

Requires Node.js 22+ (and `curl` or `wget`). The installer puts `pulsar` on
your PATH (usually `~/.local/bin` or `/usr/local/bin`); if it prints a PATH
hint, add that line to `~/.zshrc` / `~/.bashrc` and open a new terminal.

Check it worked:

```bash
pulsar --version
```

## 2. Configure a model endpoint

Pulsar talks to any OpenAI-compatible API. The simplest way is environment
variables:

```bash
export PULSAR_BASE_URL="http://localhost:1234/v1"   # LM Studio example
export PULSAR_API_KEY="not-needed"                   # if the endpoint needs a key
export PULSAR_MODEL="qwen/qwen3.8-27b"
```

Or declare named endpoints (and a default model) in `~/.pulsar/settings.json`:

```json
{
  "model": "qwen/qwen3.8-27b",
  "endpoints": [
    { "name": "mac", "url": "http://localhost:1234/v1", "kind": "local" },
    { "name": "server", "url": "https://my-server.example/v1", "apiKeyEnv": "MY_SERVER_KEY", "kind": "lan" }
  ]
}
```

No endpoint configured? `pulsar` still starts on a built-in mock model, so you
can look around the interface offline.

Run the setup check at any time — it inspects the settings files, probes each
endpoint's `/models`, shows the resolved model and prints the next step:

```bash
pulsar --doctor
```

The full environment-variable list (`PULSAR_BASE_URL`, `PULSAR_API_KEY`,
`PULSAR_MODEL`, `PULSAR_LM_ENDPOINTS`, `PULSAR_LM_ENDPOINT_MODELS`,
`PULSAR_CONTEXT_WINDOW`, `PULSAR_SEARXNG_URL`, `PULSAR_PEERS`, …) is in the
[README](README.md#environment-variables).

## 3. Run it

```bash
pulsar                  # interactive terminal session
pulsar --safe-auto      # unattended: works end-to-end, defers destructive commands
```

Inside a session: type a request, or `/help` for commands. Handy ones:

- `/help <question>` — ask Pulsar's help worker about Pulsar's settings/features (it can configure Pulsar for you)
- `/model` — switch model (shows which endpoint serves each model) · `/endpoint` — switch endpoint
- `/autonomy` — permission rung (ask / auto / safe-auto / full-auto); Shift+Tab steps it
- `/resources` — endpoints and health
- `/resource-aware [on|off]` — resource-aware admission control (own-load gate, background floor, observed KPI); `/resource-analytics` — session traffic report
- `/rewind` — go back to an earlier message (restores files + conversation)
- `/compact` — summarize the conversation to free context
- `/cost`, `/config`, `/doctor` — session diagnostics

## 4. Let another agent drive it (MCP)

Every Pulsar session can serve itself over MCP:

```bash
pulsar --serve --safe-auto --workspace ./my-project --port 45300
# prints: MCP_URL=http://127.0.0.1:45300/mcp
```

Register that URL in any MCP-capable client (another Pulsar, an IDE agent, …)
and drive the session with `send_message`, `get_status`, `get_todos`, `get_transcript`,
`get_result`, `run_command`, `cancel_turn`. Inside an interactive session,
`/mcp-serve on` starts the same HTTP MCP server without restarting; the TUI
stays interactive.

Multiple Pulsar sessions can also find each other (`pulsar_peers` tool, or
`PULSAR_PEERS` env for containers) and hand work off between themselves.

## 5. Experimental channel (optional)

```bash
curl -fsSL https://raw.githubusercontent.com/devquasar-ai/pulsar/main/install.sh | bash -s -- --channel next
pulsar-next --version
```

The experimental channel (`pulsar-next`) carries the newest preview of the
mainline build — new features land there first (right now it carries v0.128.0,
the subagent router). It installs side by side with the stable `pulsar` and
shares `~/.pulsar`.

**Subagent routing** (v0.128.0 preview, off by default): route subagent
(`task`) runs to candidate models per task class — configure
`subagentRouting.classes` in settings (e.g. `light: ["mac/qwen/qwen3.8-27b"]`)
and pass `class: "light"` on the task call; the router picks the first
available candidate (skipping disabled/down/misconfigured or, with
resource-aware on, congested endpoints). See the README.

**Resource-aware admission control** (off by default, in both channels): with
it on, Pulsar gates its own traffic per endpoint — a priority queue with one
slot reserved for your turn, a background floor (`subagentFloor`, default 2)
so subagent work is never starved, and a flood gate driven by its own observed
TTFT / tokens-per-sec KPI. Turn it on with `"resourceAware": { "enabled": true }`
in settings or `pulsar --resource-aware`; see `/resource-aware` and
`/resource-analytics` in the session.

## Troubleshooting

- **`pulsar: command not found`** — the launcher directory is not on PATH; the
  installer prints the exact `export PATH=...` line to add.
- **`Node.js 22+ is required`** — install Node 22 (`brew install node` on
  macOS, or https://nodejs.org / nvm) and re-run the installer.
- **No model configured** — check `PULSAR_BASE_URL` / `~/.pulsar/settings.json`;
  run `pulsar --doctor` inside a session or `/endpoint` to see endpoints and
  health.
- **Feedback** — open an issue at https://github.com/devquasar-ai/pulsar
  (include `pulsar --version`).
