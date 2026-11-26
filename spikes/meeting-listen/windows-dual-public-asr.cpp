// VI-S2 公开 WAV 双流隔离样本：不打印或保存转写正文。
#include <sherpa-onnx/c-api/c-api.h>
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>

#include <algorithm>
#include <cstdint>
#include <cstring>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>
#include <vector>

namespace {
struct State {
    const SherpaOnnxOnlineStream* stream = nullptr;
    const SherpaOnnxWave* wave = nullptr;
    int32_t offset = 0;
    int32_t decode_steps = 0;
    int32_t partial_updates = 0;
    bool input_finished = false;
    std::string last_text;
};

bool observe(const SherpaOnnxOnlineRecognizer* recognizer, State& state) {
    const SherpaOnnxOnlineRecognizerResult* result =
        SherpaOnnxGetOnlineStreamResult(recognizer, state.stream);
    if (!result) return false;
    const std::string text = result->text ? result->text : "";
    SherpaOnnxDestroyOnlineRecognizerResult(result);
    if (text.size() > 4096) return false;
    if (!text.empty() && text != state.last_text) ++state.partial_updates;
    state.last_text = text;
    return true;
}

bool decode_ready(const SherpaOnnxOnlineRecognizer* recognizer, State& state) {
    int limit = 1000;
    while (SherpaOnnxIsOnlineStreamReady(recognizer, state.stream) && --limit > 0) {
        SherpaOnnxDecodeOnlineStream(recognizer, state.stream);
        ++state.decode_steps;
        if (!observe(recognizer, state)) return false;
    }
    return limit > 0;
}

void print_bool(bool value) { std::cout << (value ? "true" : "false"); }

std::string sha256(const std::string& value) {
    BCRYPT_ALG_HANDLE algorithm = nullptr;
    BCRYPT_HASH_HANDLE hash = nullptr;
    DWORD object_size = 0;
    DWORD returned = 0;
    std::string result;
    if (BCryptOpenAlgorithmProvider(&algorithm, BCRYPT_SHA256_ALGORITHM, nullptr, 0) < 0) return result;
    if (BCryptGetProperty(algorithm, BCRYPT_OBJECT_LENGTH,
                          reinterpret_cast<PUCHAR>(&object_size), sizeof(object_size),
                          &returned, 0) < 0) goto done;
    {
        std::vector<UCHAR> object(object_size);
        if (BCryptCreateHash(algorithm, &hash, object.data(), object_size, nullptr, 0, 0) < 0)
            goto done;
        if (BCryptHashData(hash, reinterpret_cast<PUCHAR>(const_cast<char*>(value.data())),
                           static_cast<ULONG>(value.size()), 0) < 0) goto done;
        UCHAR bytes[32] = {};
        if (BCryptFinishHash(hash, bytes, sizeof(bytes), 0) < 0) goto done;
        std::ostringstream hex;
        hex << std::hex << std::setfill('0');
        for (UCHAR byte : bytes) hex << std::setw(2) << static_cast<unsigned>(byte);
        result = hex.str();
    }
done:
    if (hash) BCryptDestroyHash(hash);
    BCryptCloseAlgorithmProvider(algorithm, 0);
    return result;
}
}  // namespace

int main(int argc, char** argv) {
    if (argc != 4) {
        std::cerr << "usage: model-directory public-wav-0 public-wav-1\n";
        return 3;
    }
    const std::string model = argv[1];
    const std::string encoder = model + "\\encoder-epoch-99-avg-1.int8.onnx";
    const std::string decoder = model + "\\decoder-epoch-99-avg-1.onnx";
    const std::string joiner = model + "\\joiner-epoch-99-avg-1.int8.onnx";
    const std::string tokens = model + "\\tokens.txt";

    SherpaOnnxOnlineRecognizerConfig config{};
    config.feat_config.sample_rate = 16000;
    config.feat_config.feature_dim = 80;
    config.model_config.transducer.encoder = encoder.c_str();
    config.model_config.transducer.decoder = decoder.c_str();
    config.model_config.transducer.joiner = joiner.c_str();
    config.model_config.tokens = tokens.c_str();
    config.model_config.provider = "cpu";
    config.model_config.num_threads = 2;
    config.decoding_method = "greedy_search";

    const SherpaOnnxOnlineRecognizer* recognizer = SherpaOnnxCreateOnlineRecognizer(&config);
    if (!recognizer) {
        std::cerr << "recognizer_unavailable\n";
        return 2;
    }
    State lanes[2];
    bool ready = true;
    for (int i = 0; i < 2; ++i) {
        lanes[i].stream = SherpaOnnxCreateOnlineStream(recognizer);
        lanes[i].wave = SherpaOnnxReadWave(argv[i + 2]);
        if (!lanes[i].stream || !lanes[i].wave || lanes[i].wave->num_samples <= 0) ready = false;
    }
    if (ready) {
        while (!lanes[0].input_finished || !lanes[1].input_finished) {
            for (auto& lane : lanes) {
                if (lane.input_finished) continue;
                const int32_t remaining = lane.wave->num_samples - lane.offset;
                const int32_t count = std::min<int32_t>(1600, remaining);
                if (count > 0) {
                    SherpaOnnxOnlineStreamAcceptWaveform(
                        lane.stream, lane.wave->sample_rate, lane.wave->samples + lane.offset, count);
                    lane.offset += count;
                    if (!decode_ready(recognizer, lane)) ready = false;
                }
                if (lane.offset == lane.wave->num_samples) {
                    SherpaOnnxOnlineStreamInputFinished(lane.stream);
                    lane.input_finished = true;
                    if (!decode_ready(recognizer, lane)) ready = false;
                }
            }
            if (!ready) break;
        }
    }
    const bool both_nonempty = ready && !lanes[0].last_text.empty() && !lanes[1].last_text.empty();
    const bool different_results = both_nonempty && lanes[0].last_text != lanes[1].last_text;
    const std::string lane0_sha = sha256(lanes[0].last_text);
    const std::string lane1_sha = sha256(lanes[1].last_text);
    State baseline[2];
    bool baseline_ready = ready;
    if (baseline_ready) {
        for (int i = 0; i < 2; ++i) {
            baseline[i].wave = lanes[i].wave;
            baseline[i].stream = SherpaOnnxCreateOnlineStream(recognizer);
            if (!baseline[i].stream) { baseline_ready = false; break; }
            while (baseline[i].offset < baseline[i].wave->num_samples) {
                const int32_t count = std::min<int32_t>(1600, baseline[i].wave->num_samples - baseline[i].offset);
                SherpaOnnxOnlineStreamAcceptWaveform(baseline[i].stream, baseline[i].wave->sample_rate,
                                                    baseline[i].wave->samples + baseline[i].offset, count);
                baseline[i].offset += count;
                if (!decode_ready(recognizer, baseline[i])) { baseline_ready = false; break; }
            }
            if (!baseline_ready) break;
            SherpaOnnxOnlineStreamInputFinished(baseline[i].stream);
            baseline[i].input_finished = true;
            if (!decode_ready(recognizer, baseline[i])) { baseline_ready = false; break; }
        }
    }
    const bool matches_sequential_baseline = baseline_ready &&
        lanes[0].last_text == baseline[0].last_text &&
        lanes[1].last_text == baseline[1].last_text;
    std::cout << "{\"schema_version\":\"yonder-meeting-audio-windows-dual-public-asr/v1\","
                 "\"platform\":\"windows\",\"public_audio_only\":true,"
                 "\"transcript_saved\":false,\"streams_created\":";
    print_bool(lanes[0].stream && lanes[1].stream);
    std::cout << ",\"both_input_finished\":";
    print_bool(lanes[0].input_finished && lanes[1].input_finished);
    std::cout << ",\"lane0_sample_count\":" << (lanes[0].wave ? lanes[0].wave->num_samples : 0)
              << ",\"lane1_sample_count\":" << (lanes[1].wave ? lanes[1].wave->num_samples : 0)
              << ",\"lane0_decode_steps\":" << lanes[0].decode_steps
              << ",\"lane1_decode_steps\":" << lanes[1].decode_steps
              << ",\"lane0_partial_updates\":" << lanes[0].partial_updates
              << ",\"lane1_partial_updates\":" << lanes[1].partial_updates
              << ",\"lane0_text_bytes\":" << lanes[0].last_text.size()
              << ",\"lane1_text_bytes\":" << lanes[1].last_text.size()
              << ",\"lane0_text_sha256\":\"" << lane0_sha
              << "\",\"lane1_text_sha256\":\"" << lane1_sha
              << "\",\"matches_sequential_baseline\":";
    print_bool(matches_sequential_baseline);
    std::cout
              << ",\"both_nonempty\":";
    print_bool(both_nonempty);
    std::cout << ",\"different_results\":";
    print_bool(different_results);
    std::cout << ",\"admission_ready\":false}\n";

    for (auto& lane : baseline) {
        if (lane.stream) SherpaOnnxDestroyOnlineStream(lane.stream);
    }
    for (auto& lane : lanes) {
        if (lane.wave) SherpaOnnxFreeWave(lane.wave);
        if (lane.stream) SherpaOnnxDestroyOnlineStream(lane.stream);
    }
    SherpaOnnxDestroyOnlineRecognizer(recognizer);
    return ready && both_nonempty && different_results && matches_sequential_baseline ? 0 : 2;
}
