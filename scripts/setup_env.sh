#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
VENV_DIR="$SCRIPT_DIR/.venv"
REQ_FILE="$REPO_DIR/requirements.txt"

echo "[*] Diretório do repositório: $REPO_DIR"

if ! command -v python3 >/dev/null 2>&1; then
  echo "[!] python3 não encontrado no sistema."
  exit 1
fi

if [[ ! -d "$VENV_DIR" ]]; then
  echo "[*] Criando ambiente virtual em scripts/.venv..."
  python3 -m venv "$VENV_DIR"
else
  echo "[*] Ambiente virtual scripts/.venv já existe."
fi

# Garante pip disponível dentro do venv
"$VENV_DIR/bin/python" -m ensurepip --upgrade >/dev/null 2>&1 || true
"$VENV_DIR/bin/pip" install --upgrade pip >/dev/null

if [[ -f "$REQ_FILE" ]]; then
  echo "[*] Instalando dependências de requirements.txt..."
  "$VENV_DIR/bin/pip" install -r "$REQ_FILE"
else
  echo "[!] Aviso: requirements.txt não encontrado em $REQ_FILE"
fi

if [[ -f "$SCRIPT_DIR/recon_check.sh" ]]; then
  chmod +x "$SCRIPT_DIR/recon_check.sh"
  echo "[+] Permissão de execução aplicada em scripts/recon_check.sh"
fi

chmod +x "$SCRIPT_DIR/setup_env.sh"

echo ""
echo "[OK] Setup concluído!"
echo "Para ativar o ambiente virtual no seu terminal atual, execute:"
echo "  source scripts/.venv/bin/activate"