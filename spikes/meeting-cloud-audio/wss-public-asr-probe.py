"""公开双路 WAV → 本机 WSS → Linux sherpa-onnx 流式识别；不保存正文。"""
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

import numpy as np
import sherpa_onnx
from websockets.asyncio.client import connect
from websockets.asyncio.server import serve

SAMPLE_RATE = 16000
FRAME_SAMPLES = 1600
TAIL = 10560
LANES = ("microphone", "system")


def recognizer_for(model: Path):
    return sherpa_onnx.OnlineRecognizer.from_transducer(
        tokens=str(model / "tokens.txt"),
        encoder=str(model / "encoder-epoch-99-avg-1.int8.onnx"),
        decoder=str(model / "decoder-epoch-99-avg-1.onnx"),
        joiner=str(model / "joiner-epoch-99-avg-1.int8.onnx"),
        num_threads=2, sample_rate=SAMPLE_RATE, feature_dim=80,
    )


def chunks(path: Path, lane: int) -> list[bytes]:
    result = []
    with wave.open(str(path), "rb") as source:
        if (source.getnchannels(), source.getsampwidth(), source.getframerate()) != (1, 2, SAMPLE_RATE):
            raise ValueError("public WAV must be mono PCM16 16 kHz")
        while payload := source.readframes(FRAME_SAMPLES):
            result.append(struct.pack("!BII", lane, len(result), len(payload)) + payload)
    return result


def accept(recognizer, stream, payload: bytes) -> str:
    samples = np.frombuffer(payload, dtype="<i2").astype(np.float32) / 32768
    stream.accept_waveform(SAMPLE_RATE, samples)
    while recognizer.is_ready(stream):
        recognizer.decode_stream(stream)
    return recognizer.get_result(stream)


def finish(recognizer, stream) -> str:
    stream.accept_waveform(SAMPLE_RATE, np.zeros(TAIL, dtype=np.float32))
    stream.input_finished()
    while recognizer.is_ready(stream):
        recognizer.decode_stream(stream)
    return recognizer.get_result(stream)


def baseline(recognizer, frames: list[bytes]) -> str:
    stream = recognizer.create_stream()
    for frame in frames:
        accept(recognizer, stream, frame[9:])
    return finish(recognizer, stream)


def certs(root: Path):
    key, cert = root / "probe.key", root / "probe.crt"
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes",
                    "-keyout", str(key), "-out", str(cert), "-days", "1",
                    "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost"],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.load_cert_chain(cert, key)
    client = ssl.create_default_context(cafile=str(cert))
    return server, client


async def run(model: Path, paths: tuple[Path, Path], realtime: bool = False) -> dict:
    frames = [chunks(paths[i], i) for i in range(2)]
    recognizer = recognizer_for(model)

    async def handler(ws):
        hello = json.loads(await ws.recv())
        if hello != {"type": "hello", "token": "public-asr-probe", "schema": 1}:
            await ws.send(json.dumps({"type": "rejected"}))
            return
        control = {"received": [0, 0], "updates": [0, 0], "last": ["", ""], "final": ["", ""]}
        streams = [recognizer.create_stream(), recognizer.create_stream()]
        await ws.send(json.dumps({"type": "ready"}))
        async for message in ws:
            if isinstance(message, str):
                if json.loads(message).get("type") != "stop":
                    await ws.send(json.dumps({"type": "error"}))
                    continue
                control["final"] = [finish(recognizer, stream) for stream in streams]
                await ws.send(json.dumps({"type": "final", "texts": control["final"],
                                          "updates": control["updates"],
                                          "received": control["received"]}, ensure_ascii=False))
                return
            if len(message) < 9:
                await ws.send(json.dumps({"type": "error"}))
                continue
            lane, sequence, length = struct.unpack("!BII", message[:9])
            if lane > 1 or sequence != control["received"][lane] or length != len(message) - 9 or length > FRAME_SAMPLES * 2:
                await ws.send(json.dumps({"type": "error"}))
                continue
            text = accept(recognizer, streams[lane], message[9:])
            control["received"][lane] += 1
            if text and text != control["last"][lane]:
                control["updates"][lane] += 1
            control["last"][lane] = text
            await ws.send(json.dumps({"type": "received", "lane": LANES[lane],
                                      "next_sequence": control["received"][lane],
                                      "partial": text}, ensure_ascii=False))

    with tempfile.TemporaryDirectory(prefix="yonder-public-asr-wss-") as temp:
        server_ssl, client_ssl = certs(Path(temp))
        async with serve(handler, "127.0.0.1", 0, ssl=server_ssl, compression=None,
                         max_size=8192, max_queue=8) as server:
            uri = f"wss://localhost:{server.sockets[0].getsockname()[1]}"
            started = time.perf_counter()
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "public-asr-probe", "schema": 1}))
                if json.loads(await ws.recv()).get("type") != "ready":
                    raise RuntimeError("hello rejected")
                partial_seen = [0, 0]
                first_partial_ms = [None, None]
                max_frame_ack_ms = 0.0
                audio_started = time.perf_counter()
                for index in range(max(map(len, frames))):
                    if realtime:
                        await asyncio.sleep(max(0, audio_started + index * 0.1 - time.perf_counter()))
                    for lane in range(2):
                        if index >= len(frames[lane]):
                            continue
                        sent_at = time.perf_counter()
                        await ws.send(frames[lane][index])
                        reply = json.loads(await ws.recv())
                        max_frame_ack_ms = max(max_frame_ack_ms, (time.perf_counter() - sent_at) * 1000)
                        if reply.get("type") != "received" or reply.get("lane") != LANES[lane]:
                            raise RuntimeError("frame not accepted")
                        if reply.get("partial"):
                            partial_seen[lane] += 1
                            if first_partial_ms[lane] is None:
                                first_partial_ms[lane] = round((time.perf_counter() - audio_started) * 1000, 3)
                await ws.send(json.dumps({"type": "stop"}))
                final = json.loads(await ws.recv())
            elapsed_ms = round((time.perf_counter() - started) * 1000, 3)
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "public-asr-probe", "schema": 1}))
                if json.loads(await ws.recv()).get("type") != "ready":
                    raise RuntimeError("second session rejected")
                await ws.send(frames[0][1])
                out_of_order_rejected = json.loads(await ws.recv()).get("type") == "error"
                await ws.send(frames[0][0])
                first = json.loads(await ws.recv())
                await ws.send(frames[0][0])
                duplicate_rejected = json.loads(await ws.recv()).get("type") == "error"
                await ws.send(json.dumps({"type": "stop"}))
                isolated = json.loads(await ws.recv())
                second_session_isolated = (first.get("next_sequence") == 1 and
                                           isolated.get("received") == [1, 0])
            async with connect(uri, ssl=client_ssl, proxy=None, compression=None,
                               max_size=8192, max_queue=8) as ws:
                await ws.send(json.dumps({"type": "hello", "token": "wrong", "schema": 1}))
                unauthorized_rejected = json.loads(await ws.recv()).get("type") == "rejected"
    expected = [baseline(recognizer, lane_frames) for lane_frames in frames]
    texts = final["texts"]
    return {"schema_version": "yonder-public-wss-dual-asr-probe/v1", "platform": sys.platform,
            "public_audio_only": True, "wss_loopback_tls": True,
            "sherpa_onnx_version": sherpa_onnx.__version__, "lane_frame_counts": final["received"],
            "partial_update_counts": final["updates"], "partial_frame_counts": partial_seen,
            "realtime_paced": realtime, "first_partial_ms": first_partial_ms,
            "max_frame_ack_ms": round(max_frame_ack_ms, 3),
            "both_final_nonempty": all(texts), "final_matches_sequential_baseline": texts == expected,
            "final_sha256": [hashlib.sha256(text.encode()).hexdigest() for text in texts],
            "service_final_after_input_closed": final.get("type") == "final",
            "second_session_isolated": second_session_isolated,
            "out_of_order_rejected": out_of_order_rejected,
            "duplicate_rejected": duplicate_rejected,
            "unauthorized_rejected": unauthorized_rejected,
            "roundtrip_ms": elapsed_ms, "transcript_saved": False, "admission_ready": False}


if __name__ == "__main__":
    if len(sys.argv) not in (4, 5) or (len(sys.argv) == 5 and sys.argv[4] != "--realtime"):
        raise SystemExit("usage: wss-public-asr-probe.py MODEL_DIR PUBLIC_0.wav PUBLIC_1.wav [--realtime]")
    result = asyncio.run(run(Path(sys.argv[1]).resolve(),
                             (Path(sys.argv[2]).resolve(), Path(sys.argv[3]).resolve()),
                             realtime=len(sys.argv) == 5))
    print(json.dumps(result, ensure_ascii=False, sort_keys=True))
    raise SystemExit(0 if result["both_final_nonempty"] and result["final_matches_sequential_baseline"]
                     and all(result["partial_update_counts"]) and result["second_session_isolated"]
                     and result["out_of_order_rejected"] and result["duplicate_rejected"]
                     and result["unauthorized_rejected"] else 2)
