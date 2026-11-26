#!/usr/bin/env python3
"""只用模型包内公开 WAV 验证 Windows sherpa-onnx；不输出或保存转写正文。"""

from __future__ import annotations

import hashlib
import json
import subprocess
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ASR = HERE / "target" / "asr"
RUNTIME_ARCHIVE = ASR / "sherpa-onnx-v2.0.1-win-x64-shared-MD-Release-no-tts.tar.bz2"
MODEL_ARCHIVE = ASR / "sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23.tar.bz2"
RUNTIME = ASR / "sherpa-onnx-v2.0.1-win-x64-shared-MD-Release-no-tts"
MODEL = ASR / "sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23"
EXPECTED_RUNTIME_SHA = "11fd6a50b97eed38b54fb16d8219f49b16aa7f6a8e43a042316469ef47652e82"
EXPECTED_MODEL_SHA = "2cbd71b640d9c37d3784f29367333a4577b0398b62e9deeed418170b081cba8b"


def sha(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def windows_path(path: Path) -> str:
    return subprocess.check_output(["wslpath", "-w", str(path.resolve())], text=True).strip()


def main() -> int:
    if sha(RUNTIME_ARCHIVE) != EXPECTED_RUNTIME_SHA or sha(MODEL_ARCHIVE) != EXPECTED_MODEL_SHA:
        raise SystemExit("ASR archive checksum mismatch")
    executable = RUNTIME / "bin" / "sherpa-onnx.exe"
    flags = [
        f"--tokens={windows_path(MODEL / 'tokens.txt')}",
        f"--encoder={windows_path(MODEL / 'encoder-epoch-99-avg-1.int8.onnx')}",
        f"--decoder={windows_path(MODEL / 'decoder-epoch-99-avg-1.onnx')}",
        f"--joiner={windows_path(MODEL / 'joiner-epoch-99-avg-1.int8.onnx')}",
    ]
    samples = []
    for sample_id in ("0", "1"):
        wav = MODEL / "test_wavs" / f"{sample_id}.wav"
        start = time.monotonic()
        try:
            completed = subprocess.run(
                [str(executable), *flags, windows_path(wav)],
                capture_output=True,
                timeout=30,
                check=False,
            )
            result = next(
                (
                    json.loads(line)
                    for line in completed.stderr.decode("utf-8", "replace").splitlines()
                    if line.strip().startswith('{ "text":')
                ),
                None,
            )
            transcript = result.get("text", "") if isinstance(result, dict) else ""
            chinese_count = sum("\u4e00" <= char <= "\u9fff" for char in transcript)
            samples.append(
                {
                    "sample_id": sample_id,
                    "wav_sha256": sha(wav),
                    "exit_code": completed.returncode,
                    "duration_ms": round((time.monotonic() - start) * 1000),
                    "transcript_character_count": len(transcript),
                    "transcript_sha256": hashlib.sha256(transcript.encode()).hexdigest(),
                    "chinese_character_count": chinese_count,
                    "is_final": bool(result.get("is_final")) if isinstance(result, dict) else False,
                    "recognition_nonempty_chinese": completed.returncode == 0 and chinese_count > 0,
                }
            )
        except subprocess.TimeoutExpired:
            samples.append({"sample_id": sample_id, "timeout": True, "recognition_nonempty_chinese": False})
    result = {
        "schema_version": "yonder-meeting-audio-public-asr-smoke/v1",
        "platform": "windows",
        "runtime_version": "sherpa-onnx 2.0.1",
        "runtime_archive_sha256": EXPECTED_RUNTIME_SHA,
        "model_archive_sha256": EXPECTED_MODEL_SHA,
        "runtime_executable_sha256": sha(executable),
        "public_audio_only": True,
        "transcript_saved": False,
        "samples": samples,
        "admission_ready": False,
    }
    print(json.dumps(result, ensure_ascii=False, sort_keys=True))
    return 0 if all(sample.get("recognition_nonempty_chinese") for sample in samples) else 2


if __name__ == "__main__":
    raise SystemExit(main())
