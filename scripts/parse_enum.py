import argparse
import json
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
DEFAULT_CONFIG = BASE_DIR / "config" / "targets.json"

MITIGATIONS = {
    21: "FTP: preferir SFTP/FTPS, restringir acesso por rede e aplicar rate limiting/bloqueio de tentativas.",
    80: "HTTP/Web: usar HTTPS, implementar bloqueio progressivo/rate limiting no login, hashing forte de senhas e MFA.",
    139: "NetBIOS/SMB: desabilitar sessões nulas e versões legadas inseguras, segmentar a rede e bloquear exposição externa.",
    445: "SMB: desabilitar sessões nulas e SMBv1, aplicar políticas de senha fortes e restringir origem via firewall.",
}


def parse_ports(raw_ports: str | None) -> list[int]:
    if not raw_ports:
        return []
    parsed: list[int] = []
    for item in raw_ports.split(","):
        token = item.strip()
        if not token:
            continue
        port = int(token)
        if not (1 <= port <= 65535):
            raise ValueError(f"Porta fora do intervalo válido: {port}")
        if port not in parsed:
            parsed.append(port)
    return parsed


def load_config(config_path: Path) -> dict[str, list]:
    if not config_path.exists():
        return {"targets": [], "ports": []}
    data = json.loads(config_path.read_text(encoding="utf-8"))
    targets = [str(ip).strip() for ip in data.get("targets", []) if str(ip).strip()]
    ports = [int(p) for p in data.get("ports", [])]
    return {"targets": targets, "ports": ports}


def save_config(config_path: Path, targets: list[str], ports: list[int]) -> None:
    config_path.parent.mkdir(parents=True, exist_ok=True)
    payload = {
        "targets": list(dict.fromkeys(targets)),
        "ports": list(dict.fromkeys(ports)),
    }
    config_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")


def resolve_scope(
    cli_ip: str | None, cli_ports: str | None, config_path: Path
) -> tuple[list[str], list[int]]:
    cfg = load_config(config_path)
    targets = cfg["targets"]
    ports = cfg["ports"]
    updated = False

    if cli_ip:
        for ip in [x.strip() for x in cli_ip.split(",") if x.strip()]:
            if ip not in targets:
                targets.append(ip)
                updated = True

    new_ports = parse_ports(cli_ports)
    for port in new_ports:
        if port not in ports:
            ports.append(port)
            updated = True

    if not targets:
        raise ValueError(
            f"Nenhum IP configurado e '{config_path}' está vazio. Informe --ip na primeira execução."
        )

    if not ports:
        ports = [21, 80, 139, 445]
        updated = True

    if updated or not config_path.exists():
        save_config(config_path, targets, ports)

    return targets, ports


def summarize_log(log_path: Path) -> list[str]:
    if not log_path.exists():
        return []
    markers = ("user:[", "Sharename", "Domain=", "PORT", "open")
    return [
        line.strip()
        for line in log_path.read_text(encoding="utf-8", errors="ignore").splitlines()
        if any(marker in line for marker in markers)
    ]


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Persiste IPs e portas em JSON e consolida análises de mitigação."
    )
    parser.add_argument("--ip", help="IP ou lista separada por vírgula para persistir no JSON.")
    parser.add_argument("--ports", help="Portas separadas por vírgula (ex.: 21,80,445) para persistir no JSON.")
    parser.add_argument("--config", type=Path, default=DEFAULT_CONFIG, help="Caminho do arquivo JSON.")
    parser.add_argument("--log", type=Path, help="Arquivo de saída local para resumir achados.")
    args = parser.parse_args()

    targets, ports = resolve_scope(args.ip, args.ports, args.config)
    print(f"Alvos ({len(targets)}): {', '.join(targets)}")
    print(f"Portas ({len(ports)}): {', '.join(str(p) for p in ports)}")

    for ip in targets:
        for port in ports:
            guidance = MITIGATIONS.get(
                port,
                "Serviço genérico: aplicar princípio do menor privilégio, firewall restritivo e monitoramento de falhas.",
            )
            print(f"  [{ip}:{port}] {guidance}")

    if args.log:
        findings = summarize_log(args.log)
        print(f"\nAchados relevantes em {args.log}: {len(findings)}")
        for item in findings[:25]:
            print(f"  - {item}")


if __name__ == "__main__":
    main()