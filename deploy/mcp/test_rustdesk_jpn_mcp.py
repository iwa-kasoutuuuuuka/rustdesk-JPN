import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rustdesk_jpn_mcp as mcp


class RustDeskJpnMcpTests(unittest.TestCase):
    def test_initialize_ping_and_tools_list(self):
        init_resp = mcp.handle_jsonrpc({"jsonrpc": "2.0", "id": 1, "method": "initialize"})
        self.assertIsNotNone(init_resp)
        self.assertEqual(init_resp["result"]["protocolVersion"], mcp.PROTOCOL_VERSION)
        self.assertEqual(init_resp["result"]["serverInfo"]["name"], "rustdesk-jpn-ops")

        self.assertIsNone(
            mcp.handle_jsonrpc({"jsonrpc": "2.0", "method": "notifications/initialized"})
        )

        ping_resp = mcp.handle_jsonrpc({"jsonrpc": "2.0", "id": 2, "method": "ping"})
        self.assertEqual(ping_resp["result"], {})

        tools_resp = mcp.handle_jsonrpc({"jsonrpc": "2.0", "id": 3, "method": "tools/list"})
        names = {t["name"] for t in tools_resp["result"]["tools"]}
        self.assertEqual(
            names,
            {
                "get_server_info",
                "check_server_health",
                "list_containers",
                "run_backup",
                "send_wol",
            },
        )

        unknown = mcp.handle_jsonrpc({"jsonrpc": "2.0", "id": 4, "method": "unknown/method"})
        self.assertEqual(unknown["error"]["code"], -32601)

    def test_get_server_info_redacts_oauth_secrets(self):
        with tempfile.TemporaryDirectory() as tmp:
            deploy = Path(tmp)
            (deploy / ".env").write_text(
                "PUBLIC_DOMAIN=home-pc.tail12345.ts.net\n"
                "GOOGLE_CLIENT_ID=id-public-value\n"
                "GOOGLE_CLIENT_SECRET=SUPER_SECRET_VALUE\n",
                encoding="utf-8",
            )
            (deploy / "data-pub").mkdir()
            (deploy / "data-pub" / "id_ed25519.pub").write_text("pub", encoding="utf-8")

            resp = mcp.handle_jsonrpc(
                {
                    "jsonrpc": "2.0",
                    "id": 10,
                    "method": "tools/call",
                    "params": {"name": "get_server_info", "arguments": {}},
                },
                deploy_dir=deploy,
            )
            serialized = json.dumps(resp, ensure_ascii=False)
            self.assertNotIn("SUPER_SECRET_VALUE", serialized)
            self.assertNotIn("id-public-value", serialized)

            data = json.loads(resp["result"]["content"][0]["text"])
            self.assertEqual(data["public_domain"], "home-pc.tail12345.ts.net")
            self.assertTrue(data["google_oauth_configured"])
            self.assertTrue(data["public_key_ready"])
            self.assertTrue(data["private_key_isolated"])
            self.assertEqual(
                data["webclient_url"], "https://home-pc.tail12345.ts.net/webclient/"
            )

    def test_build_wol_magic_packet_validates_mac(self):
        pkt = mcp.build_wol_magic_packet("AA:BB:CC:DD:EE:FF")
        self.assertEqual(len(pkt), 102)
        self.assertEqual(pkt[:6], b"\xff" * 6)
        self.assertEqual(pkt[6:12], bytes.fromhex("AABBCCDDEEFF"))

        pkt_dash = mcp.build_wol_magic_packet("aa-bb-cc-dd-ee-ff")
        self.assertEqual(pkt, pkt_dash)

        for bad in ["", "not-a-mac", "AA:BB:CC:DD:EE", "AA:BB:CC:DD:EE:GG; calc.exe"]:
            with self.assertRaises(ValueError):
                mcp.build_wol_magic_packet(bad)

    def test_unknown_tool_returns_is_error(self):
        resp = mcp.handle_jsonrpc(
            {
                "jsonrpc": "2.0",
                "id": 99,
                "method": "tools/call",
                "params": {"name": "rm_rf", "arguments": {}},
            }
        )
        self.assertTrue(resp["result"]["isError"])

    def test_missing_executable_reports_command_name(self):
        res = mcp._run_subprocess(["nonexistent-binary-jpn-test"], timeout_s=5)
        self.assertFalse(res["ok"])
        self.assertIn("nonexistent-binary-jpn-test", res["error"])
        self.assertNotIn("None", res["error"])


if __name__ == "__main__":
    unittest.main()
