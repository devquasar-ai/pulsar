#!/usr/bin/env bash
# ============================================================
# Pulsar installer (preview)
#
#   curl -fsSL https://raw.githubusercontent.com/devquasar-ai/pulsar/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --channel next
#   bash install.sh --from-file ./pulsar.tar.gz
#
# Downloads the compiled harness (no source code) from the public release
# repository, verifies its SHA-256, installs it under
#   ~/.local/share/pulsar/<channel>/<version>
# and puts a launcher on your PATH:
#   stable channel       -> `pulsar`
#   experimental channel -> `pulsar-next`
#
# Options:
#   --channel stable|next     which build to install (default: stable)
#   --from-file <tarball>     install from a local tarball instead of downloading
#   --install-root <dir>      where versions live (default ~/.local/share/pulsar)
#   --bin-dir <dir>           where the launcher goes (default: first writable
#                             dir on PATH: ~/.local/bin, /opt/homebrew/bin, /usr/local/bin)
#   --no-intro                skip the intro entirely
#   --no-animation, --quick   show the intro statically (no animation)
#   --quiet                   less output
#   --uninstall               remove this channel's install and launcher
#   -h, --help                this help
# ============================================================
set -euo pipefail

REPO="${PULSAR_RELEASE_REPO:-devquasar-ai/pulsar}"
CHANNEL="stable"
FROM_FILE=""
INSTALL_ROOT="${PULSAR_INSTALL_ROOT:-$HOME/.local/share/pulsar}"
BIN_DIR="${PULSAR_BIN_DIR:-}"
NO_INTRO=0
NO_ANIM="${PULSAR_NO_ANIMATION:-0}"
QUIET=0
UNINSTALL=0

if [ -t 1 ]; then
  C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'; C_CYAN=$'\033[36m'; C_GREEN=$'\033[32m'
  C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_MAGENTA=$'\033[35m'; C_RESET=$'\033[0m'
else
  C_BOLD=""; C_DIM=""; C_CYAN=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_MAGENTA=""; C_RESET=""
fi
info() { [ "$QUIET" = 1 ] || echo "${C_GREEN}==>${C_RESET} $*"; }
warn() { echo "${C_YELLOW}warning:${C_RESET} $*" >&2; }
fail() { echo "${C_RED}error:${C_RESET} $*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Pulsar installer (preview)

  curl -fsSL https://raw.githubusercontent.com/devquasar-ai/pulsar/main/install.sh | bash
  curl -fsSL .../install.sh | bash -s -- --channel next
  bash install.sh --from-file ./pulsar.tar.gz

Options:
  --channel stable|next     which build to install (default: stable)
  --from-file <tarball>     install from a local tarball instead of downloading
  --install-root <dir>      where versions live (default ~/.local/share/pulsar)
  --bin-dir <dir>           where the launcher goes
  --no-intro                skip the intro entirely
  --no-animation, --quick   show the intro statically (no animation)
  --quiet                   less output
  --uninstall               remove this channel's install and launcher
  -h, --help                this help
USAGE
}

# --- PLACEHOLDER COPY — refine the wording before wider sharing ----------
# The intro is shown once during installation: a small rotating-pulsar
# animation (skippable with any key) and, under it, the core values of
# Pulsar: local-first, resource-aware, autonomous with control, connected
# by design (every Pulsar is an MCP server — agents can talk to each other).
# `--no-animation` / `--quick` prints it statically; `--no-intro` skips it.
show_intro_plain() {
  cat <<'EOF'

            /
      ··   /·
    ··    ·  ··
    ·    ★    ·
    ··  ·    ··
      ·/   ··
      /

  Pulsar — a local-first agent harness for your terminal

  ● Local-first — your models, your compute, your data
  ● Resource-aware — knows what the machine can do and never overloads it
  ● Autonomous, in control — plans and acts on its own; you stay in control of anything destructive
  ● Connected by design — every Pulsar is an MCP server — agents can talk to each other
  ● Any model — works with any OpenAI-compatible endpoint

  Preview build — intro copy is placeholder and will be refined.

EOF
}

show_intro() {
  [ "$NO_INTRO" = 1 ] && return 0
  [ "$QUIET" = 1 ] && return 0
  if command -v node >/dev/null 2>&1; then
    PULSAR_INTRO_NO_ANIM="$NO_ANIM" PULSAR_INTRO_DURATION="${PULSAR_INTRO_DURATION:-2800}" \
      node - <<'PULSAR_INTRO_JS' || show_intro_plain
// Pulsar installer intro: a small rotating-pulsar animation + core values.
// Runs under Node 22+ (already required by the installer). Env:
//   PULSAR_INTRO_NO_ANIM=1   static final frame only (no animation)
//   PULSAR_INTRO_DURATION    animation length in ms (default 2800)
//   PULSAR_INTRO_FORCE_ANIM  animate even when stdout is not a TTY (tests)
import * as fs from 'node:fs';
import * as tty from 'node:tty';

process.stdout.on('error', () => process.exit(0));
const env = process.env;
const isTTY = !!process.stdout.isTTY || env.PULSAR_INTRO_FORCE_ANIM === '1';
const noAnim = env.PULSAR_INTRO_NO_ANIM === '1';
const duration = Math.max(600, Number(env.PULSAR_INTRO_DURATION) || 2800);
const color = isTTY && !env.NO_COLOR;
const C = {
  reset: color ? '\x1b[0m' : '', bold: color ? '\x1b[1m' : '', dim: color ? '\x1b[2m' : '',
  cyan: color ? '\x1b[36m' : '', bright: color ? '\x1b[96m' : '', magenta: color ? '\x1b[35m' : '',
  yellow: color ? '\x1b[93m' : '', green: color ? '\x1b[32m' : ''
};

const W = 19, H = 7, cx = (W - 1) / 2, cy = (H - 1) / 2;
const STAR = ['·', '✧', '✦', '★', '✦', '✧'];

function renderFrame(t) {
  // t = 0..1 phase over the animation; angle rotates once, ring expands
  const ang = t * Math.PI * 2;
  const bx = Math.cos(ang), by = Math.sin(ang); // screen coords (y down)
  const ringR = ((t * 3) % 1) * 8.2;
  const pulse = Math.floor(t * 18) % STAR.length;
  const grid = Array.from({ length: H }, () => Array(W).fill(' '));
  for (let y = 0; y < H; y++) {
    for (let x = 0; x < W; x++) {
      const dx = x - cx, dy = y - cy;              // character-space coords (beams)
      const r = Math.hypot(dx, dy * 2.1);          // visual radius (rings)
      if (r < 1.1) continue; // star drawn separately
      const along = dx * bx + dy * by;
      const perp = Math.abs(-dx * by + dy * bx);
      if (Math.abs(along) >= 1.2 && Math.abs(along) <= 8.2 && perp <= 0.55) {
        const vx = Math.sign(along) * bx, vy = Math.sign(along) * by;
        let g;
        if (Math.abs(vx) > 1.7 * Math.abs(vy)) g = '─';
        else if (Math.abs(vy) > 1.7 * Math.abs(vx)) g = '│';
        else g = vx * vy > 0 ? '\\' : '/';
        grid[y][x] = Math.abs(along) > 2.2 ? g : '·';
        continue;
      }
      if (Math.abs(r - ringR) < 0.62 && r < 8.4) grid[y][x] = '·';
    }
  }
  // star at the centre
  grid[Math.round(cy)][Math.round(cx)] = STAR[pulse];

  const out = [];
  for (let y = 0; y < H; y++) {
    let line = '';
    for (let x = 0; x < W; x++) {
      const ch = grid[y][x];
      if (ch === ' ') { line += ' '; continue; }
      const dx = x - cx, dy = y - cy, r = Math.hypot(dx, dy * 2.1);
      if (r < 1.1) line += `${C.bold}${C.yellow}${ch}${C.reset}`;
      else if (ch === '·' && Math.abs(r - ringR) < 0.62) line += `${C.dim}${C.cyan}${ch}${C.reset}`;
      else if (ch === '·') line += `${C.dim}${C.bright}${ch}${C.reset}`;
      else line += `${C.bright}${ch}${C.reset}`;
    }
    out.push(line);
  }
  return out;
}

const TAGLINE = `${C.bold}Pulsar${C.reset} ${C.dim}—${C.reset} a local-first agent harness for your terminal`;
const VALUES = [
  [`${C.bold}Local-first${C.reset}`, 'your models, your compute, your data'],
  [`${C.bold}Resource-aware${C.reset}`, 'knows what the machine can do and never overloads it'],
  [`${C.bold}Autonomous, in control${C.reset}`, 'plans and acts on its own; you stay in control of anything destructive'],
  [`${C.bold}Connected by design${C.reset}`, 'every Pulsar is an MCP server — agents can talk to each other'],
  [`${C.bold}Any model${C.reset}`, 'works with any OpenAI-compatible endpoint']
];
const NOTE = `${C.dim}Preview build — intro copy is placeholder and will be refined.${C.reset}`;

function finalBlock() {
  const art = renderFrame(0.875); // a nice static frame (diagonal beam + pulse ring)
  const lines = [...art, '', `  ${TAGLINE}`, ''];
  for (const [k, v] of VALUES) lines.push(`  ${C.cyan}●${C.reset} ${k} ${C.dim}— ${v}${C.reset}`);
  lines.push('', `  ${NOTE}`, '');
  return lines;
}

function frameBlock(t) {
  const art = renderFrame(t);
  return [...art, '', `  ${TAGLINE}`, `  ${C.dim}press any key to skip${C.reset}`];
}

function writeLines(lines, first) {
  if (first) {
    process.stdout.write(lines.join('\n') + '\n');
  } else {
    process.stdout.write(`\x1b[${lines.length}A`);
    process.stdout.write(lines.map(l => `\x1b[2K${l}\n`).join(''));
  }
}

async function main() {
  if (!isTTY || noAnim) {
    process.stdout.write(finalBlock().join('\n') + '\n');
    return;
  }
  let skipped = false;
  let ttyStream = null;
  const cleanup = () => {
    try { if (ttyStream) { ttyStream.setRawMode(false); ttyStream.destroy(); } } catch {}
    ttyStream = null;
    try { process.stdout.write('\x1b[?25h'); } catch {}
  };
  const onSig = () => { cleanup(); process.exit(130); };
  process.on('SIGINT', onSig);
  process.on('SIGTERM', onSig);
  try {
    const fd = fs.openSync('/dev/tty', 'r');
    ttyStream = new tty.ReadStream(fd);
    ttyStream.setRawMode(true);
    ttyStream.resume();
    ttyStream.on('data', () => { skipped = true; });
  } catch { ttyStream = null; }
  process.stdout.write('\x1b[?25l');
  const start = Date.now();
  let lastCount = 0;
  let first = true;
  try {
    for (;;) {
      const el = Date.now() - start;
      const t = Math.min(1, el / duration);
      const block = frameBlock(t);
      writeLines(block, first);
      first = false;
      lastCount = block.length;
      if (skipped || el >= duration) break;
      await new Promise(r => setTimeout(r, 70));
    }
  } finally {
    cleanup();
  }
  // replace the animation block with the final static intro + values
  const fin = finalBlock();
  process.stdout.write(`\x1b[${lastCount}A`);
  process.stdout.write(fin.map(l => `\x1b[2K${l}\n`).join(''));
}

main().catch(() => {
  // never break the installer over the intro
  process.stdout.write('\x1b[?25h');
  process.exit(0);
});
PULSAR_INTRO_JS
  else
    show_intro_plain
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --channel) CHANNEL="${2:-}"; shift 2 ;;
    --channel=*) CHANNEL="${1#*=}"; shift ;;
    --from-file) FROM_FILE="${2:-}"; shift 2 ;;
    --from-file=*) FROM_FILE="${1#*=}"; shift ;;
    --install-root) INSTALL_ROOT="${2:-}"; shift 2 ;;
    --install-root=*) INSTALL_ROOT="${1#*=}"; shift ;;
    --bin-dir) BIN_DIR="${2:-}"; shift 2 ;;
    --bin-dir=*) BIN_DIR="${1#*=}"; shift ;;
    --no-intro) NO_INTRO=1; shift ;;
    --no-animation|--quick) NO_ANIM=1; shift ;;
    --quiet|-q) QUIET=1; shift ;;
    --uninstall) UNINSTALL=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) fail "unknown option: $1 (try --help)" ;;
  esac
done

case "$CHANNEL" in
  stable) LAUNCHER="pulsar" ;;
  next|experimental) CHANNEL="next"; LAUNCHER="pulsar-next" ;;
  *) fail "unknown channel '$CHANNEL' (use stable or next)" ;;
esac

if [ "$UNINSTALL" = 1 ]; then
  rm -rf "${INSTALL_ROOT:?}/$CHANNEL"
  if [ -n "$BIN_DIR" ]; then rm -f "$BIN_DIR/$LAUNCHER"; fi
  for d in "$HOME/.local/bin" /opt/homebrew/bin /usr/local/bin; do
    [ -f "$d/$LAUNCHER" ] && rm -f "$d/$LAUNCHER" && info "removed $d/$LAUNCHER"
  done
  info "Pulsar ($CHANNEL) uninstalled. Your ~/.pulsar settings and sessions were not touched."
  exit 0
fi

# --- prerequisites ------------------------------------------------------
if ! command -v node >/dev/null 2>&1; then
  fail "Node.js 22+ is required and 'node' was not found on PATH.
  macOS:  brew install node
  Linux:  https://nodejs.org/  (or nvm install 22)
  Then re-run this installer."
fi
NODE_MAJOR="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)"
if [ "${NODE_MAJOR:-0}" -lt 22 ]; then
  fail "Node.js 22+ is required (found $(node --version 2>/dev/null || echo unknown)). Upgrade Node and re-run."
fi

# Intro: rotating-pulsar animation + core values (any key skips; --quick/--no-animation static).
show_intro

if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
  fail "curl or wget is required to download Pulsar."
fi

fetch() { # fetch <url> <outfile>
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 3 --connect-timeout 15 -o "$2" "$1"
  else
    wget -q -O "$2" "$1"
  fi
}

sha256_of() {
  if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | awk '{print $1}'
  else echo ""; fi
}

TMPDIR_PULSAR="$(mktemp -d "${TMPDIR:-/tmp}/pulsar-install.XXXXXX")"
trap 'rm -rf "$TMPDIR_PULSAR"' EXIT

TARBALL="$FROM_FILE"
if [ -n "$FROM_FILE" ]; then
  [ -f "$FROM_FILE" ] || fail "tarball not found: $FROM_FILE"
  info "using local tarball: $FROM_FILE"
else
  BASE_URL="https://github.com/${REPO}/releases/download/${CHANNEL}"
  TARBALL="$TMPDIR_PULSAR/pulsar.tar.gz"
  info "downloading Pulsar ($CHANNEL) from github.com/${REPO}…"
  fetch "$BASE_URL/pulsar.tar.gz" "$TARBALL" || fail "download failed: $BASE_URL/pulsar.tar.gz
  Check the channel name and that the release exists."
  if fetch "$BASE_URL/SHA256SUMS" "$TMPDIR_PULSAR/SHA256SUMS" 2>/dev/null; then
    EXPECTED="$(awk '$2 == "pulsar.tar.gz" || $2 == "*pulsar.tar.gz" {print $1}' "$TMPDIR_PULSAR/SHA256SUMS" | head -1)"
    ACTUAL="$(sha256_of "$TARBALL")"
    if [ -n "$EXPECTED" ] && [ -n "$ACTUAL" ]; then
      [ "$EXPECTED" = "$ACTUAL" ] || fail "SHA-256 mismatch for pulsar.tar.gz (expected $EXPECTED, got $ACTUAL)"
      info "checksum verified"
    else
      warn "could not verify checksum (missing SHA256SUMS entry or checksum tool)"
    fi
  else
    warn "no SHA256SUMS in the release — skipping checksum verification"
  fi
fi

# --- unpack -------------------------------------------------------------
STAGE="$TMPDIR_PULSAR/stage"
mkdir -p "$STAGE"
info "unpacking…"
tar -xzf "$TARBALL" -C "$STAGE" || fail "could not unpack $TARBALL"
[ -f "$STAGE/dist/cli/main.js" ] || fail "tarball does not contain dist/cli/main.js — is this a Pulsar release?"

VERSION="$(node -e '
  const fs = require("fs");
  for (const p of [process.argv[1], process.argv[2]]) {
    try { const v = JSON.parse(fs.readFileSync(p, "utf8")).version; if (v) { console.log(String(v).replace(/^v/, "")); process.exit(0); } } catch {}
  }
  console.log("0.0.0");
' "$STAGE/dist/build-info.json" "$STAGE/package.json" 2>/dev/null || echo "0.0.0")"
[ -n "$VERSION" ] || VERSION="0.0.0"

DEST="$INSTALL_ROOT/$CHANNEL/$VERSION"
info "installing Pulsar v$VERSION ($CHANNEL) into $DEST"
mkdir -p "$INSTALL_ROOT/$CHANNEL"
rm -rf "$DEST"
mv "$STAGE" "$DEST"
ln -sfn "$DEST" "$INSTALL_ROOT/$CHANNEL/current"

# --- launcher on PATH ---------------------------------------------------
path_has() { case ":$PATH:" in *":$1:"*) return 0 ;; *) return 1 ;; esac; }

if [ -z "$BIN_DIR" ]; then
  if [ -d "$HOME/.local/bin" ] && path_has "$HOME/.local/bin"; then
    BIN_DIR="$HOME/.local/bin"
  elif [ -d "/opt/homebrew/bin" ] && [ -w "/opt/homebrew/bin" ]; then
    BIN_DIR="/opt/homebrew/bin"
  elif [ -d "/usr/local/bin" ] && [ -w "/usr/local/bin" ]; then
    BIN_DIR="/usr/local/bin"
  elif path_has "$HOME/.local/bin"; then
    BIN_DIR="$HOME/.local/bin"
  else
    BIN_DIR="$HOME/.local/bin"
  fi
fi
mkdir -p "$BIN_DIR"
LAUNCHER_PATH="$BIN_DIR/$LAUNCHER"
cat > "$LAUNCHER_PATH" <<EOF
#!/usr/bin/env bash
# Pulsar launcher (generated by the Pulsar installer)
# PULSAR_LAUNCHER tells the running session its own command name, so the
# Herdr integration can report a resume command (\`<name> --resume <id>\`).
export PULSAR_LAUNCHER="\$(basename "\$0")"
exec node "$INSTALL_ROOT/$CHANNEL/current/dist/cli/main.js" "\$@"
EOF
chmod +x "$LAUNCHER_PATH"
info "launcher installed: $LAUNCHER_PATH"

# --- verify -------------------------------------------------------------
if INSTALLED_VERSION="$("$LAUNCHER_PATH" --version 2>/dev/null | head -1)"; then
  [ -n "$INSTALLED_VERSION" ] || INSTALLED_VERSION="v$VERSION"
else
  warn "could not verify the install with '$LAUNCHER --version' — check: node $INSTALL_ROOT/$CHANNEL/current/dist/cli/main.js --version"
  INSTALLED_VERSION="v$VERSION"
fi

echo
echo "${C_GREEN}${C_BOLD}✓ Pulsar $INSTALLED_VERSION ($CHANNEL) installed${C_RESET} → ${C_CYAN}$LAUNCHER${C_RESET} ($LAUNCHER_PATH)"

if ! path_has "$BIN_DIR"; then
  echo
  echo "${C_YELLOW}$BIN_DIR is not on your PATH yet.${C_RESET} Add this line to your shell profile (~/.zshrc or ~/.bashrc):"
  echo "  ${C_CYAN}export PATH=\"$BIN_DIR:\$PATH\"${C_RESET}"
  echo "…then open a new terminal (or run: export PATH=\"$BIN_DIR:\$PATH\")."
fi

cat <<EOF

${C_BOLD}Next steps${C_RESET}
  1. Point Pulsar at a model endpoint (any OpenAI-compatible server — LM Studio,
     Ollama, vLLM, LiteLLM, a remote gateway…). Either export:
       export PULSAR_BASE_URL="http://localhost:1234/v1"
       export PULSAR_API_KEY="..."        # if your endpoint needs one
       export PULSAR_MODEL="qwen/qwen3.8-27b"
     or declare named endpoints in ~/.pulsar/settings.json:
       { "endpoints": [ { "name": "local", "url": "http://localhost:1234/v1" } ] }
     With no endpoint configured, \`$LAUNCHER\` starts on a built-in mock model.

  2. Start a session:
       $LAUNCHER                  # interactive terminal session
       $LAUNCHER --safe-auto      # unattended: works end-to-end, defers destructive commands
       $LAUNCHER --serve          # headless HTTP MCP server (other agents drive it)
       $LAUNCHER --help           # all options

  3. Read the quickstart:  $INSTALL_ROOT/$CHANNEL/current/QUICKSTART.md
     (or docs at https://github.com/${REPO})

  $([ "$CHANNEL" = "next" ] && echo "Experimental channel — expect rough edges. Stable installs as \`pulsar\`." || echo "Tip: try the experimental channel with --channel next (installs as \`pulsar-next\`).")
EOF
