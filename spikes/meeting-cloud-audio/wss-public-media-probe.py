"""公开 WAV 的隔离 WSS 媒体传输样本；不连接产品 Gateway 或 ASR。"""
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
import time
import wave

from websockets.asyncio.client import connect
from websockets.asyncio.server import serve

FRAME_SAMPLES = 1600
FRAME_HEADER = struct.Struct("!BIQI")  # lane, sequence, synthetic media timestamp ns, payload bytes
FRAME_DURATION_NS = 100_000_000
QUEUE_LIMIT = 8
LANES = ("microphone", "system")


def public_frames(path: Path, lane: int) -> tuple[list[bytes], str]:
    frames: list[bytes] = []
    digest = hashlib.sha256()
    with wave.open(str(path), "rb") as source:
        if source.getnchannels() != 1 or source.getsampwidth() != 2 or source.getframerate() != 16000:
            raise ValueError("public WAV must be mono PCM16 16 kHz")
        sequence = 0
        while payload := source.readframes(FRAME_SAMPLES):
            digest.update(payload)
            frames.append(FRAME_HEADER.pack(lane, sequence, sequence * FRAME_DURATION_NS,
                                            len(payload)) + payload)
            sequence += 1
    return frames, digest.hexdigest()


async def handler(ws):
    hello = json.loads(await ws.recv())
    if hello != {"type": "hello", "token": "public-probe", "schema": 1}:
        await ws.send(json.dumps({"type": "rejected"}))
        return
    await ws.send(json.dumps({"type": "ready"}))
    expected = [0, 0]
    last_timestamp = [-1, -1]
    hashes = [hashlib.sha256(), hashlib.sha256()]
    async for message in ws:
        if isinstance(message, str):
            control = json.loads(message)
            if control.get("type") == "stop":
                await ws.send(json.dumps({"type": "stop_ack", "counts": expected,
                                          "hashes": [item.hexdigest() for item in hashes]}))
                return
            await ws.send(json.dumps({"type": "error", "reason": "control_unknown"}))
            continue
        if len(message) < FRAME_HEADER.size:
            await ws.send(json.dumps({"type": "error", "reason": "frame_short"}))
            continue
        lane, sequence, timestamp_ns, length = FRAME_HEADER.unpack_from(message)
        if lane > 1 or length != len(message) - FRAME_HEADER.size or length > FRAME_SAMPLES * 2:
            await ws.send(json.dumps({"type": "error", "reason": "frame_invalid"}))
            continue
        if sequence != expected[lane]:
            await ws.send(json.dumps({"type": "error", "reason": "sequence_invalid"}))
            continue
        if timestamp_ns <= last_timestamp[lane]:
            await ws.send(json.dumps({"type": "error", "reason": "timestamp_invalid"}))
            continue
        hashes[lane].update(message[FRAME_HEADER.size:])
        expected[lane] += 1
        last_timestamp[lane] = timestamp_ns
        await asyncio.sleep(0.003)  # 隔离样本模拟慢处理，不是 ASR。
        await ws.send(json.dumps({"type": "received", "lane": LANES[lane],
                                  "next_sequence": expected[lane]}))


def certificate(root: Path) -> tuple[ssl.SSLContext, ssl.SSLContext]:
    key, cert = root / "probe.key", root / "probe.crt"
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                    "-keyout", str(key), "-out", str(cert), "-days", "1",
                    "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.load_cert_chain(cert, key)
    client = ssl.create_default_context(cafile=str(cert))
    return server, client


async def run(paths: tuple[Path, Path]) -> dict:
    frames_by_lane = [public_frames(paths[i], i) for i in range(2)]
    with tempfile.TemporaryDirectory(prefix="yonder-public-wss-") as temporary:
        server_ssl, client_ssl = certificate(Path(temporary))
        async with serve(handler, "127.0.0.1", 0, ssl=server_ssl, compression=None,
                         max_size=8192, max_queue=8) as server:
            port = server.sockets[0].getsockname()[1]
            uri = f"wss://localhost:{port}"
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "public-probe", "schema": 1}))
                if json.loads(await ws.recv())["type"] != "ready":
                    raise RuntimeError("hello rejected")
                sent = [0, 0]
                for index in range(max(len(x[0]) for x in frames_by_lane)):
                    for lane, (frames, _) in enumerate(frames_by_lane):
                        if index >= len(frames):
                            continue
                        await ws.send(frames[index])
                        receipt = json.loads(await ws.recv())
                        if receipt != {"type": "received", "lane": LANES[lane],
                                       "next_sequence": index + 1}:
                            raise RuntimeError("receipt mismatch")
                        sent[lane] += 1
                await ws.send(json.dumps({"type": "stop"}))
                full = json.loads(await ws.recv())
            full_match = (full.get("counts") == sent and
                          full.get("hashes") == [x[1] for x in frames_by_lane])
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "public-probe", "schema": 1}))
                await ws.recv()
                media = asyncio.Queue(maxsize=QUEUE_LIMIT)
                for frame in frames_by_lane[0][0][:QUEUE_LIMIT]:
                    media.put_nowait(frame)
                queue_peak = media.qsize()
                try:
                    media.put_nowait(frames_by_lane[0][0][QUEUE_LIMIT])
                    queue_overflow_rejected = False
                except asyncio.QueueFull:
                    queue_overflow_rejected = True
                stop_requested = asyncio.Event()
                timestamps = {"requested": 0.0}
                async def writer():
                    frame = await media.get()
                    await ws.send(frame)
                    timestamps["requested"] = time.perf_counter()
                    stop_requested.set()
                    receipt = json.loads(await ws.recv())
                    if receipt.get("type") != "received":
                        raise RuntimeError("media not acknowledged")
                    if not stop_requested.is_set():
                        raise RuntimeError("stop request missing")
                    await ws.send(json.dumps({"type": "stop"}))
                    return json.loads(await ws.recv())
                priority = await writer()
                stop_ack_ms = round((time.perf_counter() - timestamps["requested"]) * 1000, 3)
                queued_after_stop = media.qsize()
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "invalid", "schema": 1}))
                rejected = json.loads(await ws.recv()).get("type") == "rejected"
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "public-probe", "schema": 1}))
                await ws.recv()
                await ws.send(frames_by_lane[0][0][0])
                first_receipt = json.loads(await ws.recv())
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "public-probe", "schema": 1}))
                await ws.recv()
                await ws.send(frames_by_lane[0][0][1])
                reconnect_error = json.loads(await ws.recv())
                await ws.send(json.dumps({"type": "stop"}))
                reconnect_stop = json.loads(await ws.recv())
                reconnect_without_state_rejected = (
                    first_receipt.get("next_sequence") == 1
                    and reconnect_error.get("reason") == "sequence_invalid"
                    and reconnect_stop.get("counts") == [0, 0]
                )
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "public-probe", "schema": 1}))
                await ws.recv()
                await ws.send(frames_by_lane[0][0][0])
                valid_timestamp_receipt = json.loads(await ws.recv())
                original = frames_by_lane[0][0][1]
                stale_timestamp = FRAME_HEADER.pack(0, 1, 0,
                                                    len(original) - FRAME_HEADER.size) + original[FRAME_HEADER.size:]
                await ws.send(stale_timestamp)
                timestamp_error = json.loads(await ws.recv())
                await ws.send(json.dumps({"type": "stop"}))
                timestamp_stop = json.loads(await ws.recv())
                backward_timestamp_rejected = (
                    valid_timestamp_receipt.get("next_sequence") == 1
                    and timestamp_error.get("reason") == "timestamp_invalid"
                    and timestamp_stop.get("counts") == [1, 0]
                )
    return {"schema_version": "yonder-public-media-wss-probe/v1", "platform": sys.platform,
            "public_audio_only": True, "loopback_tls": True, "asr_connected": False,
            "unauthorized_rejected": rejected, "two_lane_hash_match": full_match,
            "lane_frame_counts": sent, "max_media_queue": queue_peak,
            "queue_limit": QUEUE_LIMIT, "queue_overflow_rejected": queue_overflow_rejected,
            "queued_after_stop": queued_after_stop, "stop_preempted_queued_media":
            priority.get("type") == "stop_ack" and priority.get("counts") == [1, 0]
            and queued_after_stop == QUEUE_LIMIT - 1,
            "stop_ack_ms": stop_ack_ms, "transcript_saved": False,
            "reconnect_without_state_rejected": reconnect_without_state_rejected,
            "synthetic_media_timestamps": True,
            "backward_timestamp_rejected": backward_timestamp_rejected,
            "recovery_protocol_ready": False,
            "admission_ready": False}


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("usage: wss-public-media-probe.py PUBLIC_WAV_0 PUBLIC_WAV_1")
    result = asyncio.run(run((Path(sys.argv[1]), Path(sys.argv[2]))))
    print(json.dumps(result, sort_keys=True))
    raise SystemExit(0 if result["unauthorized_rejected"] and result["two_lane_hash_match"]
                     and result["queue_overflow_rejected"] and result["stop_preempted_queued_media"]
                     and result["reconnect_without_state_rejected"]
                     and result["backward_timestamp_rejected"] else 2)
