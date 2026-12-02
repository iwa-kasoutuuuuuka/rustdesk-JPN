#!/usr/bin/env python3
"""Local stdio MCP server for RustDesk-JPN home server ops and Wake-on-LAN.

Uses only the Python standard library, exposes an allowlisted set of tools,
never executes arbitrary shell commands, and redacts OAuth secrets.
"""

from __future__ import annotations

import ipaddress
import json
import os
import re
import socket
import subprocess
import sys
from pathlib import Path
from typing import Any

PROTOCOL_VERSION = "2024-11-05"
SERVER_INFO = {"name": "rustdesk-jpn-ops", "version": "1.0.0"}
DEFAULT_DEPLOY_DIR = Path(__file__).resolve().parent.parent

_DOMAIN_RE = re.compile(r"^[A-Za-z0-9.-]+(:[0-9]{1,5})?$")
_MAC_STRIP_RE = re.compile(r"[:\-\.]")


def _parse_env_file(env_path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    if not env_path.is_file():
        return values
    for raw_line in env_path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        values[key.strip()] = val.strip().strip('"').strip("'")
    return values


def build_wol_magic_packet(mac_address: str) -> bytes:
    """Validate a MAC address and construct a 102-byte Wake-on-LAN packet."""
    if not isinstance(mac_address, str):
        raise ValueError("MAC address must be a string")
    cleaned = _MAC_STRIP_RE.sub("", mac_address.strip())
    if len(cleaned) != 12 or not re.fullmatch(r"[0-9A-Fa-f]{12}", cleaned):
        raise ValueError(
            "Invalid MAC address format; expected 12 hex digits (e.g. AA:BB:CC:DD:EE:FF)"
        )
    mac_bytes = bytes.fromhex(cleaned)
    return b"\xff" * 6 + mac_bytes * 16


def _validate_broadcast_ip(ip_str: str) -> str:
    addr = ipaddress.IPv4Address(ip_str.strip())
    return str(addr)


def _run_subprocess(cmd: list[str], timeout_s: int) -> dict[str, Any]:
    try:
        proc = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=timeout_s,
            shell=False,
        )
        return {
            "ok": proc.returncode == 0,
            "exit_code": proc.returncode,
            "stdout": proc.stdout.strip(),
            "stderr": proc.stderr.strip(),
        }
    except FileNotFoundError as exc:
        target = exc.filename or (cmd[0] if cmd else "unknown")
        return {"ok": False, "error": f"Executable not found: {target}"}
    except subprocess.TimeoutExpired:
        return {"ok": False, "error": f"Command timed out after {timeout_s}s"}


def _tool_get_server_info(deploy_dir: Path) -> dict[str, Any]:
    env_path = deploy_dir / ".env"
    env_map = _parse_env_file(env_path)
    raw_domain = env_map.get("PUBLIC_DOMAIN", "")
    is_valid_domain = bool(
        raw_domain
        and raw_domain != "your-pc.your-tailnet.ts.net"
        and _DOMAIN_RE.match(raw_domain)
    )
    pub_key_path = deploy_dir / "data-pub" / "id_ed25519.pub"
    leaked_priv_path = deploy_dir / "data-pub" / "id_ed25519"
    client_json_path = deploy_dir / "rustdesk-jpn.json"

    return {
        "deploy_dir": str(deploy_dir),
        "env_exists": env_path.is_file(),
        "public_domain": raw_domain if is_valid_domain else None,
        "google_oauth_configured": bool(
            env_map.get("GOOGLE_CLIENT_ID") and env_map.get("GOOGLE_CLIENT_SECRET")
        ),
        "public_key_ready": pub_key_path.is_file(),
        "private_key_isolated": not leaked_priv_path.exists(),
        "client_json_exists": client_json_path.is_file(),
        "webclient_url": f"https://{raw_domain}/webclient/" if is_valid_domain else None,
        "webclient2_url": f"https://{raw_domain}/webclient2/" if is_valid_domain else None,
    }


def _tool_check_server_health(deploy_dir: Path) -> dict[str, Any]:
    script = deploy_dir / "check-home-win11.ps1"
    if not script.is_file():
        raise FileNotFoundError(f"Missing healthcheck script: {script}")
    return _run_subprocess(
        [
            "powershell.exe",
            "-NoProfile",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
            str(script),
        ],
        timeout_s=25,
    )


def _tool_list_containers() -> dict[str, Any]:
    res = _run_subprocess(
        ["docker", "ps", "-a", "--filter", "name=rustdesk-jpn-", "--format", "json"],
        timeout_s=10,
    )
    if not res.get("ok"):
        return res
    rows = []
    for line in str(res.get("stdout", "")).splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            rows.append(json.loads(line))
        except json.JSONDecodeError:
            rows.append({"raw": line})
    return {"ok": True, "containers": rows}


def _tool_run_backup(deploy_dir: Path) -> dict[str, Any]:
    script = deploy_dir / "backup-home-win11.ps1"
    if not script.is_file():
        raise FileNotFoundError(f"Missing backup script: {script}")
    # Intentionally omit -IncludeEnv so OAuth secrets are never archived via MCP.
    return _run_subprocess(
        [
            "powershell.exe",
            "-NoProfile",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
            str(script),
        ],
        timeout_s=60,
    )


def _tool_send_wol(args: dict[str, Any]) -> dict[str, Any]:
    mac = args.get("mac_address", "")
    packet = build_wol_magic_packet(mac)
    broadcast_ip = _validate_broadcast_ip(str(args.get("broadcast_ip", "255.255.255.255")))
    port = 9
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
        sent = sock.sendto(packet, (broadcast_ip, port))
    return {
        "ok": True,
        "bytes_sent": sent,
        "target": f"{broadcast_ip}:{port}",
    }


TOOLS_SPEC: list[dict[str, Any]] = [
    {
        "name": "get_server_info",
        "description": (
            "Inspect non-sensitive RustDesk-JPN home server status, domain, WebClient URLs, "
            "key isolation, and OAuth readiness (OAuth secrets are never returned)."
        ),
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "check_server_health",
        "description": (
            "Run deploy/check-home-win11.ps1 (read-only audit for containers, Tailscale Funnel, "
            "HTTPS headers, listening ports, and AC sleep setting)."
        ),
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "list_containers",
        "description": "List Docker containers matching rustdesk-jpn-* and their statuses.",
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "run_backup",
        "description": (
            "Back up deploy/data (keys) and deploy/api-data (device list DB) into deploy/backups/ "
            "via backup-home-win11.ps1 (without .env secrets)."
        ),
        "inputSchema": {"type": "object", "properties": {}, "additionalProperties": False},
    },
    {
        "name": "send_wol",
        "description": "Send a Wake-on-LAN magic packet (UDP port 9) to wake a target PC.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "mac_address": {
                    "type": "string",
                    "description": "Target MAC address (e.g. AA:BB:CC:DD:EE:FF).",
                },
                "broadcast_ip": {
                    "type": "string",
                    "description": "Optional IPv4 broadcast address (default 255.255.255.255).",
                },
            },
            "required": ["mac_address"],
            "additionalProperties": False,
        },
    },
]


def handle_tool_call(
    name: str,
    arguments: dict[str, Any] | None,
    deploy_dir: Path = DEFAULT_DEPLOY_DIR,
) -> dict[str, Any]:
    args = arguments or {}
    try:
        if name == "get_server_info":
            payload = _tool_get_server_info(deploy_dir)
        elif name == "check_server_health":
            payload = _tool_check_server_health(deploy_dir)
        elif name == "list_containers":
            payload = _tool_list_containers()
        elif name == "run_backup":
            payload = _tool_run_backup(deploy_dir)
        elif name == "send_wol":
            payload = _tool_send_wol(args)
        else:
            return {
                "content": [{"type": "text", "text": f"Unknown tool: {name}"}],
                "isError": True,
            }
        return {
            "content": [
                {"type": "text", "text": json.dumps(payload, ensure_ascii=False, indent=2)}
            ],
            "isError": False,
        }
    except Exception as exc:
        return {
            "content": [{"type": "text", "text": f"Tool '{name}' failed: {exc}"}],
            "isError": True,
        }


def handle_jsonrpc(
    request: dict[str, Any],
    deploy_dir: Path = DEFAULT_DEPLOY_DIR,
) -> dict[str, Any] | None:
    req_id = request.get("id")
    method = request.get("method", "")

    if method == "notifications/initialized":
        return None
    if method == "initialize":
        result: Any = {
            "protocolVersion": PROTOCOL_VERSION,
            "capabilities": {"tools": {}},
            "serverInfo": SERVER_INFO,
        }
    elif method == "ping":
        result = {}
    elif method == "tools/list":
        result = {"tools": TOOLS_SPEC}
    elif method == "tools/call":
        params = request.get("params") or {}
        tool_name = str(params.get("name", ""))
        tool_args = params.get("arguments")
        if tool_args is not None and not isinstance(tool_args, dict):
            return {
                "jsonrpc": "2.0",
                "id": req_id,
                "error": {"code": -32602, "message": "Invalid arguments object"},
            }
        result = handle_tool_call(tool_name, tool_args, deploy_dir=deploy_dir)
    else:
        if req_id is None:
            return None
        return {
            "jsonrpc": "2.0",
            "id": req_id,
            "error": {"code": -32601, "message": f"Method not found: {method}"},
        }

    if req_id is None:
        return None
    return {"jsonrpc": "2.0", "id": req_id, "result": result}


def serve_stdio(deploy_dir: Path | None = None) -> None:
    target_dir = deploy_dir or Path(
        os.environ.get("RUSTDESK_JPN_DEPLOY_DIR", str(DEFAULT_DEPLOY_DIR))
    )
    if hasattr(sys.stdin, "reconfigure"):
        sys.stdin.reconfigure(encoding="utf-8", errors="replace")
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    for line in sys.stdin:
        stripped = line.strip()
        if not stripped:
            continue
        try:
            req = json.loads(stripped)
            if not isinstance(req, dict):
                raise ValueError("Request must be a JSON object")
        except Exception as exc:
            err_resp = {
                "jsonrpc": "2.0",
                "id": None,
                "error": {"code": -32700, "message": f"Parse error: {exc}"},
            }
            sys.stdout.write(json.dumps(err_resp, ensure_ascii=False) + "\n")
            sys.stdout.flush()
            continue

        resp = handle_jsonrpc(req, deploy_dir=target_dir)
        if resp is not None:
            sys.stdout.write(json.dumps(resp, ensure_ascii=False) + "\n")
            sys.stdout.flush()


if __name__ == "__main__":
    serve_stdio()
