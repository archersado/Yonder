"""公开帧测试服务进程崩溃后的安全降级；SQLite 仅存序列元数据。"""
from __future__ import annotations

import argparse
import asyncio
import json
from pathlib import Path
import socket
import sqlite3
import ssl
import struct
import subprocess
import sys
import tempfile
import time
import wave

from websockets.asyncio.client import connect
from websockets.asyncio.server import serve


def first_frames(path: Path) -> list[bytes]:
    result = []
    with wave.open(str(path), "rb") as source:
        if (source.getnchannels(), source.getsampwidth(), source.getframerate()) != (1, 2, 16000):
            raise ValueError("public WAV must be mono PCM16 16 kHz")
        for sequence in range(2):
            payload = source.readframes(1600)
            if not payload:
                raise ValueError("public WAV is too short")
            result.append(struct.pack("!BII", 0, sequence, len(payload)) + payload)
    return result


def create_certificate(root: Path) -> tuple[Path, Path]:
    key, cert = root / "probe.key", root / "probe.crt"
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                    "-keyout", str(key), "-out", str(cert), "-days", "1",
                    "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return key, cert


async def server_main(port: int, cert: Path, key: Path, database: Path) -> None:
    db = sqlite3.connect(database)
    db.execute("CREATE TABLE IF NOT EXISTS sessions (id TEXT PRIMARY KEY, next_sequence INTEGER NOT NULL, state TEXT NOT NULL)")
    db.execute("UPDATE sessions SET state='interrupted' WHERE state='active'")
    db.commit()
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(cert, key)

    async def handler(ws):
        hello = json.loads(await ws.recv())
        if hello.get("type") != "hello" or hello.get("token") != "public-restart-probe":
            await ws.send(json.dumps({"type": "rejected"}))
            return
        session_id = hello.get("session_id")
        if session_id not in {"before-crash", "after-crash"}:
            await ws.send(json.dumps({"type": "rejected"}))
            return
        row = db.execute("SELECT next_sequence,state FROM sessions WHERE id=?", (session_id,)).fetchone()
        if hello.get("resume"):
            if row is None or row[1] != "active":
                await ws.send(json.dumps({"type": "lost", "next_sequence": row[0] if row else None}))
                return
            next_sequence = row[0]
        else:
            if row is not None:
                await ws.send(json.dumps({"type": "conflict"}))
                return
            db.execute("INSERT INTO sessions VALUES (?,0,'active')", (session_id,))
            db.commit()
            next_sequence = 0
        await ws.send(json.dumps({"type": "ready", "next_sequence": next_sequence}))
        async for message in ws:
            if isinstance(message, str):
                if json.loads(message).get("type") == "stop":
                    db.execute("UPDATE sessions SET state='stopped' WHERE id=?", (session_id,))
                    db.commit()
                    await ws.send(json.dumps({"type": "stop_ack", "next_sequence": next_sequence}))
                    return
                await ws.send(json.dumps({"type": "error", "reason": "control_unknown"}))
                continue
            if len(message) < 9:
                await ws.send(json.dumps({"type": "error", "reason": "frame_invalid"}))
                continue
            lane, sequence, length = struct.unpack("!BII", message[:9])
            if lane != 0 or length != len(message) - 9 or length > 3200 or sequence != next_sequence:
                await ws.send(json.dumps({"type": "error", "reason": "frame_invalid"}))
                continue
            next_sequence += 1
            db.execute("UPDATE sessions SET next_sequence=? WHERE id=?", (next_sequence, session_id))
            db.commit()
            await ws.send(json.dumps({"type": "received", "next_sequence": next_sequence}))

    try:
        async with serve(handler, "127.0.0.1", port, ssl=context, compression=None,
                         max_size=8192, max_queue=8):
            await asyncio.Future()
    finally:
        db.close()


def unused_port() -> int:
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        return sock.getsockname()[1]


def start_server(port: int, cert: Path, key: Path, database: Path):
    process = subprocess.Popen([sys.executable, str(Path(__file__).resolve()), "--server",
                                "--port", str(port), "--cert", str(cert), "--key", str(key),
                                "--database", str(database)], stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL)
    deadline = time.monotonic() + 5
    while time.monotonic() < deadline:
        if process.poll() is not None:
            raise RuntimeError("test server exited during startup")
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=0.1):
                return process
        except OSError:
            time.sleep(0.05)
    process.kill()
    process.wait()
    raise RuntimeError("test server did not listen")


async def client_main(path: Path) -> dict:
    audio = first_frames(path)
    with tempfile.TemporaryDirectory(prefix="yonder-public-restart-wss-") as temp:
        root = Path(temp)
        key, cert = create_certificate(root)
        database = root / "session-metadata.sqlite3"
        port = unused_port()
        context = ssl.create_default_context(cafile=str(cert))
        uri = f"wss://localhost:{port}"

        async def hello(session_id: str, resume: bool = False):
            ws = await connect(uri, ssl=context, proxy=None, compression=None,
                               max_size=8192, max_queue=8)
            await ws.send(json.dumps({"type": "hello", "token": "public-restart-probe",
                                      "session_id": session_id, "resume": resume}))
            return ws, json.loads(await ws.recv())

        first_process = start_server(port, cert, key, database)
        try:
            ws, ready = await hello("before-crash")
            await ws.send(audio[0])
            received = json.loads(await ws.recv())
            first_process.kill()  # 注入真实测试进程崩溃；不涉及用户进程。
            first_process.wait(timeout=5)
            process_killed = first_process.returncode is not None
            await ws.close()
        finally:
            if first_process.poll() is None:
                first_process.kill()
                first_process.wait(timeout=5)

        second_process = start_server(port, cert, key, database)
        try:
            ws, lost = await hello("before-crash", resume=True)
            await ws.close()
            ws, new_ready = await hello("after-crash")
            new_frame = struct.pack("!BII", 0, 0, len(audio[1]) - 9) + audio[1][9:]
            await ws.send(new_frame)
            new_received = json.loads(await ws.recv())
            await ws.send(json.dumps({"type": "stop"}))
            stopped = json.loads(await ws.recv())
            await ws.close()
        finally:
            second_process.kill()
            second_process.wait(timeout=5)

        with sqlite3.connect(database) as check_db:
            rows = check_db.execute("SELECT id,next_sequence,state FROM sessions ORDER BY id").fetchall()
            columns = [item[1] for item in check_db.execute("PRAGMA table_info(sessions)")]
    return {"schema_version": "yonder-public-wss-process-restart-probe/v1",
            "platform": sys.platform, "public_audio_only": True, "wss_loopback_tls": True,
            "process_killed": process_killed,
            "precrash_frame_confirmed": ready == {"type": "ready", "next_sequence": 0}
            and received == {"type": "received", "next_sequence": 1},
            "restart_reported_lost_with_next_sequence": lost == {"type": "lost", "next_sequence": 1},
            "new_segment_started_after_gap": new_ready == {"type": "ready", "next_sequence": 0}
            and new_received == {"type": "received", "next_sequence": 1}
            and stopped == {"type": "stop_ack", "next_sequence": 1},
            "metadata_rows": len(rows), "metadata_schema_audio_free": columns == ["id", "next_sequence", "state"],
            "blind_replay_after_crash": False, "asr_stream_restored": False,
            "admission_ready": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("public_wav", nargs="?")
    parser.add_argument("--server", action="store_true")
    parser.add_argument("--port", type=int)
    parser.add_argument("--cert", type=Path)
    parser.add_argument("--key", type=Path)
    parser.add_argument("--database", type=Path)
    args = parser.parse_args()
    if args.server:
        asyncio.run(server_main(args.port, args.cert, args.key, args.database))
    else:
        if not args.public_wav:
            parser.error("public WAV is required")
        result = asyncio.run(client_main(Path(args.public_wav).resolve()))
        print(json.dumps(result, sort_keys=True))
        raise SystemExit(0 if result["process_killed"] and result["precrash_frame_confirmed"]
                         and result["restart_reported_lost_with_next_sequence"]
                         and result["new_segment_started_after_gap"]
                         and result["metadata_schema_audio_free"] else 2)
