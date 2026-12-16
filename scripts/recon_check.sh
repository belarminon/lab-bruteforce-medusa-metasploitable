#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CONFIG_FILE="$REPO_DIR/config/targets.json"

IP_ARG=""
PORTS_ARG=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ip)
      IP_ARG="${2:-}"
      shift 2
      ;;
    --ports)
      PORTS_ARG="${2:-}"
      shift 2
      ;;
    *)
      if [[ -z "$IP_ARG" ]]; then
        IP_ARG="$1"
      elif [[ -z "$PORTS_ARG" ]]; then
        PORTS_ARG="$1"
      fi
      shift
      ;;
  esac
done

eval "$(python3 - "$CONFIG_FILE" "$IP_ARG" "$PORTS_ARG" <<'PY'
import json
import shlex
import sys
from pathlib import Path

config_path = Path(sys.argv[1])
ip_raw = sys.argv[2].strip()
ports_raw = sys.argv[3].strip()

data = {"targets": [], "ports": []}
if config_path.exists():
    loaded = json.loads(config_path.read_text(encoding="utf-8"))
    data["targets"] = [str(x).strip() for x in loaded.get("targets", []) if str(x).strip()]
    data["ports"] = [int(p) for p in loaded.get("ports", [])]

changed = False

if ip_raw:
    for ip in [x.strip() for x in ip_raw.split(",") if x.strip()]:
        if ip not in data["targets"]:
            data["targets"].append(ip)
            changed = True

if ports_raw:
    for p in [x.strip() for x in ports_raw.split(",") if x.strip()]:
        port_num = int(p)
        if not (1 <= port_num <= 65535):
            raise ValueError(f"Porta invalida: {port_num}")
        if port_num not in data["ports"]:
            data["ports"].append(port_num)
            changed = True

if not data["targets"]:
    raise SystemExit("Nenhum IP configurado. Passe --ip <IP> na primeira execucao.")

if not data["ports"]:
    data["ports"] = [21, 80, 139, 445]
    changed = True

if changed or not config_path.exists():
    config_path.parent.mkdir(parents=True, exist_ok=True)
    config_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")

print("TARGETS=" + shlex.quote(" ".join(data["targets"])))
print("PORTS=" + shlex.quote(" ".join(str(p) for p in data["ports"])))
PY
)"

check_tcp_port() {
  local host="$1"
  local port="$2"

  if command -v nc >/dev/null 2>&1; then
    nc -z -w 2 "$host" "$port" >/dev/null 2>&1
    return $?
  fi

  timeout 2 bash -c "</dev/tcp/$host/$port" >/dev/null 2>&1
}

for target in $TARGETS; do
  echo "=== Alvo: $target ==="
  if ! ping -c 1 -W 2 "$target" >/dev/null 2>&1; then
    echo "[!] Sem resposta ao ping em $target (verifique a rede Host-Only)."
    continue
  fi
  for port in $PORTS; do
    if check_tcp_port "$target" "$port"; then
      echo "  [+] Porta $port/tcp ABERTA"
    else
      echo "  [-] Porta $port/tcp fechada/filtrada"
    fi
  done
done