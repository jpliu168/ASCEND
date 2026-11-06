#!/usr/bin/env bash
# ASCEND-COLAB setup -- one-time install for Google Colab GPU as an ASCEND
# resource. The agent runs on YOUR laptop and reaches an ephemeral Colab GPU
# runtime over the 'colab-gpu' ssh alias, bridged by Google's official
# google-colab-cli (https://github.com/googlecolab/google-colab-cli).
# SSH availability depends on your runtime exposing the feature; GPU types
# beyond T4 (e.g. A100) depend on account entitlement and availability.
# Runs on macOS, Linux, and Windows via WSL. Requires: bash, ssh.
set -Eeuo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/.." && pwd)"

say(){ printf '\033[1m==>\033[0m %s\n' "$*"; }
warn(){ printf '\033[33m warn:\033[0m %s\n' "$*" >&2; }
ask(){ local p="$1" d="${2-}" a; printf '%s%s: ' "$p" "${d:+ [$d]}" >&2; IFS= read -r a </dev/tty || true; printf '%s' "${a:-$d}"; }

mkdir -p "$HOME/.ssh" "$HOME/.local/bin" "$HOME/.claude/skills"; chmod 700 "$HOME/.ssh"

# ---- 1. the google-colab-cli --------------------------------------------------
if command -v colab >/dev/null 2>&1; then
  say "google-colab-cli found: $(colab --version 2>/dev/null | head -1 || echo version unknown)"
else
  warn "the 'colab' CLI is not installed."
  if command -v uv >/dev/null 2>&1; then
    a="$(ask 'Install it now (uv tool install google-colab-cli)? [Y/n]' Y)"
    case "$a" in [Nn]*) echo "  Install it yourself, then re-run this script."; exit 1 ;; esac
    uv tool install google-colab-cli
  elif command -v pipx >/dev/null 2>&1; then
    a="$(ask 'Install it now (pipx install google-colab-cli)? [Y/n]' Y)"
    case "$a" in [Nn]*) echo "  Install it yourself, then re-run this script."; exit 1 ;; esac
    pipx install google-colab-cli
  else
    warn "neither 'uv' nor 'pipx' found (uv recommended: https://docs.astral.sh/uv/)."
    a="$(ask 'Install via pip --user instead (python3 -m pip install --user google-colab-cli)? [Y/n]' Y)"
    case "$a" in [Nn]*) echo "  Install uv first (curl -LsSf https://astral.sh/uv/install.sh | sh), then re-run."; exit 1 ;; esac
    python3 -m pip install --user google-colab-cli
  fi
  export PATH="$HOME/.local/bin:$PATH"
  command -v colab >/dev/null 2>&1 || { echo "  'colab' still not on PATH -- open a fresh terminal and re-run."; exit 1; }
  say "google-colab-cli installed"
fi
COLAB_BIN="$(command -v colab)"

# ---- 2. an ssh key Colab accepts (ed25519/ecdsa only; RSA is rejected) --------
if [ ! -f "$HOME/.ssh/id_ed25519" ] && [ ! -f "$HOME/.ssh/id_ecdsa" ]; then
  warn "no ~/.ssh/id_ed25519 or id_ecdsa key -- Colab ssh REJECTS rsa keys."
  a="$(ask 'Generate one now (ssh-keygen -t ed25519)? [Y/n]' Y)"
  case "$a" in [Nn]*) echo "  Generate it yourself, then re-run this script."; exit 1 ;; esac
  ssh-keygen -t ed25519 -N "" -f "$HOME/.ssh/id_ed25519"
  say "created ~/.ssh/id_ed25519"
fi

# ---- 3. the 'colab-gpu' ssh alias (ProxyCommand bridge) -----------------------
SSHCFG="$HOME/.ssh/config"
if grep -q "^Host colab-gpu\$" "$SSHCFG" 2>/dev/null; then
  say "'colab-gpu' alias already in ~/.ssh/config (left untouched)"
else
  : >> "$SSHCFG"; chmod 600 "$SSHCFG"
  { printf '\n'
    cat <<EOF
# added by ASCEND setup-colab.sh ($(date +%F)) -- Google Colab GPU runtime
# bridged by google-colab-cli; absolute path because ProxyCommand runs in a
# non-login shell. Session 'gpu' is (auto-)created on first connect.
Host colab-gpu
  ProxyCommand $COLAB_BIN ssh --proxy-mode -s gpu
  User root
  StrictHostKeyChecking no
  UserKnownHostsFile /dev/null
  ServerAliveInterval 30
  ServerAliveCountMax 4
EOF
  } >> "$SSHCFG"
  say "added 'colab-gpu' to ~/.ssh/config"
fi

# ---- 4. launcher + local skill ------------------------------------------------
ln -sf "$HERE/ascend-colab/bin/ascend-colab" "$HOME/.local/bin/ascend-colab"
rm -rf "$HOME/.claude/skills/colab-gpu"
cp -R "$HERE/skills/colab-gpu" "$HOME/.claude/skills/colab-gpu"
say "installed: ascend-colab launcher + colab-gpu skill"

# ---- 5. register with the ascend-all router (optional) ------------------------
if command -v python3 >/dev/null 2>&1; then
  REG="$(ask "Register 'colab' with the ascend-all router (so it can route jobs here)? [Y/n]" Y)"
  case "$REG" in
    [Nn]*) : ;;
    *)
      python3 - <<'PY'
import json, os, datetime
p = os.path.expanduser("~/.ascend/sites.json")
try:
    reg = json.load(open(p))
    assert isinstance(reg, dict)
except Exception:
    reg = {}
reg["colab"] = {"remote": "colab-gpu", "kind": "gpu",
                "desc": "Google Colab GPU runtime (EPHEMERAL VM; T4 default, A100 by entitlement; agent on the Mac, metered compute -- release with ascend-colab --stop)",
                "mode": "local-agent",
                "added": datetime.date.today().isoformat()}
os.makedirs(os.path.dirname(p), exist_ok=True)
json.dump(reg, open(p, "w"), indent=1)
print("   registered 'colab' in ~/.ascend/sites.json (the ascend-all router now includes it)")
PY
      ;;
  esac
fi

# ---- 6. first contact ---------------------------------------------------------
echo
say "colab ready. First use walks you through Google authentication:"
echo "     ascend-colab --check          # requests a T4 runtime, shows the GPU"
echo "     ascend-colab                  # launch the agent (local) against Colab"
echo "     ascend-colab --gpu A100       # bigger card, subject to entitlement"
echo "     ascend-colab --stop           # RELEASE the runtime when done (metered!)"
