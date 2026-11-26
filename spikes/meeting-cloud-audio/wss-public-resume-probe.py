"""公开音频 WSS 回执丢失与会话丢失机制样本；不连接 ASR 或产品。"""
from __future__ import annotations

import asyncio
import hashlib
import json
from pathlib import Path
import ssl
import struct
import subprocess
import sys
import tempfile
import wave

from websockets.asyncio.client import connect
from websockets.asyncio.server import serve
from websockets.exceptions import ConnectionClosed

FRAME_SAMPLES = 1600


def frames(path: Path) -> list[bytes]:
    result = []
    with wave.open(str(path), "rb") as source:
        if (source.getnchannels(), source.getsampwidth(), source.getframerate()) != (1, 2, 16000):
            raise ValueError("public WAV must be mono PCM16 16 kHz")
        while payload := source.readframes(FRAME_SAMPLES):
            result.append(struct.pack("!BII", 0, len(result), len(payload)) + payload)
    return result


def tls(root: Path):
    key, cert = root / "probe.key", root / "probe.crt"
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                    "-keyout", str(key), "-out", str(cert), "-days", "1",
                    "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.load_cert_chain(cert, key)
    return server, ssl.create_default_context(cafile=str(cert))


async def run(path: Path) -> dict:
    audio = frames(path)
    sessions: dict[str, dict] = {}
    fault = {"ack_loss_injected": False}

    async def handler(ws):
        hello = json.loads(await ws.recv())
        if hello.get("token") != "public-resume-probe" or hello.get("type") != "hello":
            await ws.send(json.dumps({"type": "rejected"}))
            return
        session_id = hello.get("session_id")
        if session_id not in {"ack-loss", "session-lost"}:
            await ws.send(json.dumps({"type": "rejected"}))
            return
        if hello.get("resume") and session_id not in sessions:
            await ws.send(json.dumps({"type": "lost"}))
            return
        state = sessions.setdefault(session_id, {"next": 0, "digest": hashlib.sha256()})
        await ws.send(json.dumps({"type": "ready", "next_sequence": state["next"]}))
        async for message in ws:
            if isinstance(message, str):
                if json.loads(message).get("type") == "stop":
                    await ws.send(json.dumps({"type": "stop_ack", "next_sequence": state["next"],
                                              "audio_sha256": state["digest"].hexdigest()}))
                    return
                await ws.send(json.dumps({"type": "error", "reason": "control_unknown"}))
                continue
            if len(message) < 9:
                await ws.send(json.dumps({"type": "error", "reason": "frame_invalid"}))
                continue
            lane, sequence, length = struct.unpack("!BII", message[:9])
            if lane != 0 or length != len(message) - 9 or length > FRAME_SAMPLES * 2:
                await ws.send(json.dumps({"type": "error", "reason": "frame_invalid"}))
                continue
            if sequence < state["next"]:
                await ws.send(json.dumps({"type": "duplicate", "next_sequence": state["next"]}))
                continue
            if sequence > state["next"]:
                await ws.send(json.dumps({"type": "error", "reason": "sequence_gap"}))
                continue
            state["digest"].update(message[9:])
            state["next"] += 1
            if session_id == "ack-loss" and not fault["ack_loss_injected"]:
                fault["ack_loss_injected"] = True
                await ws.close(code=1011, reason="injected_ack_loss")
                return
            await ws.send(json.dumps({"type": "received", "next_sequence": state["next"]}))

    with tempfile.TemporaryDirectory(prefix="yonder-public-resume-wss-") as temp:
        server_ssl, client_ssl = tls(Path(temp))
        async with serve(handler, "127.0.0.1", 0, ssl=server_ssl, compression=None,
                         max_size=8192, max_queue=8) as server:
            uri = f"wss://localhost:{server.sockets[0].getsockname()[1]}"

            async def hello(session_id: str, resume: bool = False):
                ws = await connect(uri, ssl=client_ssl, proxy=None, compression=None,
                                   max_size=8192, max_queue=8)
                await ws.send(json.dumps({"type": "hello", "token": "public-resume-probe",
                                          "session_id": session_id, "resume": resume}))
                return ws, json.loads(await ws.recv())

            ws, first = await hello("ack-loss")
            if first != {"type": "ready", "next_sequence": 0}:
                raise RuntimeError("first session not ready")
            await ws.send(audio[0])
            try:
                await ws.recv()
                ack_was_lost = False
            except ConnectionClosed:
                ack_was_lost = True
            await ws.close()

            ws, resumed = await hello("ack-loss", resume=True)
            await ws.send(audio[0])
            duplicate = json.loads(await ws.recv())
            await ws.send(audio[1])
            second = json.loads(await ws.recv())
            await ws.send(json.dumps({"type": "stop"}))
            completed = json.loads(await ws.recv())
            await ws.close()
            expected = hashlib.sha256(audio[0][9:] + audio[1][9:]).hexdigest()
            ack_loss_reconciled = (ack_was_lost and resumed == {"type": "ready", "next_sequence": 1}
                                   and completed.get("next_sequence") == 2
                                   and completed.get("audio_sha256") == expected)
            duplicate_idempotent = duplicate == {"type": "duplicate", "next_sequence": 1}
            second_frame_received = second == {"type": "received", "next_sequence": 2}

            ws, initial = await hello("session-lost")
            await ws.send(audio[0])
            received = json.loads(await ws.recv())
            await ws.close()
            sessions.pop("session-lost")  # 模拟服务端进程/识别状态丢失。
            ws, lost = await hello("session-lost", resume=True)
            await ws.close()
            lost_session_reported = (initial == {"type": "ready", "next_sequence": 0}
                                     and received == {"type": "received", "next_sequence": 1}
                                     and lost == {"type": "lost"})

    return {"schema_version": "yonder-public-wss-resume-probe/v1", "platform": sys.platform,
            "public_audio_only": True, "wss_loopback_tls": True,
            "ack_loss_injected": fault["ack_loss_injected"],
            "ack_loss_reconciled": ack_loss_reconciled,
            "duplicate_idempotent": duplicate_idempotent,
            "second_frame_received": second_frame_received,
            "lost_session_reported": lost_session_reported,
            "blind_replay_after_loss": False, "durable_recovery_proven": False,
            "raw_audio_saved": False, "admission_ready": False}


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("usage: wss-public-resume-probe.py PUBLIC_0.wav")
    result = asyncio.run(run(Path(sys.argv[1]).resolve()))
    print(json.dumps(result, sort_keys=True))
    raise SystemExit(0 if result["ack_loss_reconciled"] and result["duplicate_idempotent"]
                     and result["second_frame_received"] and result["lost_session_reported"] else 2)
