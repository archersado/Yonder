// VI-S2 受控双路采集探针：只统计帧和错误，不复制、保存或输出 PCM。
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <audioclient.h>
#include <mmdeviceapi.h>

#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>

namespace {
struct Stream {
    IMMDevice* device = nullptr;
    IAudioClient* client = nullptr;
    IAudioCaptureClient* capture = nullptr;
    bool opened = false;
    bool started = false;
    bool stopped = false;
    std::uint64_t frames = 0;
    std::uint64_t packets = 0;
    std::uint64_t silent_packets = 0;
    HRESULT error = S_OK;
};

std::string hresult(HRESULT value) {
    std::ostringstream out;
    out << "0x" << std::uppercase << std::hex << std::setfill('0')
        << std::setw(8) << static_cast<unsigned long>(value);
    return out.str();
}

void release(Stream& stream) {
    if (stream.started) {
        const HRESULT hr = stream.client->Stop();
        stream.stopped = SUCCEEDED(hr);
        if (FAILED(hr) && SUCCEEDED(stream.error)) stream.error = hr;
        stream.started = false;
    }
    if (stream.capture) stream.capture->Release();
    if (stream.client) stream.client->Release();
    if (stream.device) stream.device->Release();
    stream.capture = nullptr;
    stream.client = nullptr;
    stream.device = nullptr;
}

bool open_stream(IMMDeviceEnumerator* enumerator, EDataFlow flow, Stream& stream) {
    HRESULT hr = enumerator->GetDefaultAudioEndpoint(flow, eConsole, &stream.device);
    if (FAILED(hr)) { stream.error = hr; return false; }
    hr = stream.device->Activate(__uuidof(IAudioClient), CLSCTX_INPROC_SERVER, nullptr,
                                 reinterpret_cast<void**>(&stream.client));
    if (FAILED(hr)) { stream.error = hr; return false; }
    WAVEFORMATEX* format = nullptr;
    hr = stream.client->GetMixFormat(&format);
    if (FAILED(hr) || !format) {
        stream.error = FAILED(hr) ? hr : E_POINTER;
        return false;
    }
    const DWORD flags = flow == eRender ? AUDCLNT_STREAMFLAGS_LOOPBACK : 0;
    hr = stream.client->Initialize(AUDCLNT_SHAREMODE_SHARED, flags, 10000000, 0, format, nullptr);
    CoTaskMemFree(format);
    if (FAILED(hr)) { stream.error = hr; return false; }
    hr = stream.client->GetService(__uuidof(IAudioCaptureClient),
                                    reinterpret_cast<void**>(&stream.capture));
    if (FAILED(hr)) { stream.error = hr; return false; }
    stream.opened = true;
    return true;
}

void drain(Stream& stream) {
    UINT32 available = 0;
    HRESULT hr = stream.capture->GetNextPacketSize(&available);
    if (FAILED(hr)) { stream.error = hr; return; }
    while (available > 0 && stream.packets < 100000) {
        BYTE* data = nullptr;
        UINT32 frames = 0;
        DWORD flags = 0;
        hr = stream.capture->GetBuffer(&data, &frames, &flags, nullptr, nullptr);
        if (FAILED(hr)) { stream.error = hr; return; }
        // data 只由 WASAPI 持有；不解引用，不复制，不落盘。
        (void)data;
        stream.frames += frames;
        ++stream.packets;
        if ((flags & AUDCLNT_BUFFERFLAGS_SILENT) != 0) ++stream.silent_packets;
        hr = stream.capture->ReleaseBuffer(frames);
        if (FAILED(hr)) { stream.error = hr; return; }
        hr = stream.capture->GetNextPacketSize(&available);
        if (FAILED(hr)) { stream.error = hr; return; }
    }
    if (stream.packets >= 100000) stream.error = E_ABORT;
}

void print_bool(bool value) { std::cout << (value ? "true" : "false"); }

void print_result(bool authorized, int duration_ms, const Stream& system,
                  const Stream& mic, HRESULT setup, bool any_start) {
    std::cout << "{\"schema_version\":\"yonder-meeting-audio-windows-dual-capture/v1\","
                 "\"platform\":\"windows\",\"authorized_start\":";
    print_bool(authorized);
    std::cout << ",\"duration_ms\":" << duration_ms << ",\"capture_started\":";
    print_bool(any_start);
    std::cout << ",\"pcm_saved\":false,\"transcript_saved\":false,"
                 "\"system_stream_opened\":";
    print_bool(system.opened);
    std::cout << ",\"mic_stream_opened\":";
    print_bool(mic.opened);
    std::cout << ",\"system_stopped\":";
    print_bool(system.stopped);
    std::cout << ",\"mic_stopped\":";
    print_bool(mic.stopped);
    std::cout << ",\"system_packets\":" << system.packets
              << ",\"mic_packets\":" << mic.packets
              << ",\"system_frames\":" << system.frames
              << ",\"mic_frames\":" << mic.frames
              << ",\"system_silent_packets\":" << system.silent_packets
              << ",\"mic_silent_packets\":" << mic.silent_packets
              << ",\"setup_hresult\":\"" << hresult(setup)
              << "\",\"system_hresult\":\"" << hresult(system.error)
              << "\",\"mic_hresult\":\"" << hresult(mic.error)
              << "\",\"admission_ready\":false}\n";
}
}  // namespace

int main(int argc, char** argv) {
    bool authorized = false;
    int duration_ms = 0;
    if (argc == 3 && std::string(argv[1]) == "--authorized-start") {
        char* end = nullptr;
        const long parsed = std::strtol(argv[2], &end, 10);
        if (end && *end == '\0' && parsed >= 1000 && parsed <= 10000) {
            authorized = true;
            duration_ms = static_cast<int>(parsed);
        } else {
            std::cerr << "duration must be 1000..10000 ms\n";
            return 3;
        }
    } else if (argc != 1) {
        std::cerr << "usage: [--authorized-start 1000..10000]\n";
        return 3;
    }
    if (!authorized) {
        Stream empty;
        print_result(false, 0, empty, empty, S_OK, false);
        return 0;
    }

    Stream system;
    Stream mic;
    const HRESULT init = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    HRESULT setup = init;
    IMMDeviceEnumerator* enumerator = nullptr;
    if (SUCCEEDED(init)) {
        setup = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_INPROC_SERVER,
                                 __uuidof(IMMDeviceEnumerator),
                                 reinterpret_cast<void**>(&enumerator));
    }
    bool any_start = false;
    if (SUCCEEDED(setup) && enumerator) {
        const bool system_open = open_stream(enumerator, eRender, system);
        const bool mic_open = open_stream(enumerator, eCapture, mic);
        if (system_open && mic_open) {
            HRESULT hr = system.client->Start();
            if (SUCCEEDED(hr)) { system.started = true; any_start = true; }
            else system.error = hr;
            if (system.started) {
                hr = mic.client->Start();
                if (SUCCEEDED(hr)) { mic.started = true; any_start = true; }
                else mic.error = hr;
            }
            if (system.started && mic.started) {
                const auto end = std::chrono::steady_clock::now() +
                                 std::chrono::milliseconds(duration_ms);
                while (std::chrono::steady_clock::now() < end &&
                       SUCCEEDED(system.error) && SUCCEEDED(mic.error)) {
                    drain(system);
                    drain(mic);
                    Sleep(10);
                }
            }
        }
        enumerator->Release();
    }
    release(system);
    release(mic);
    if (SUCCEEDED(init)) CoUninitialize();
    print_result(true, duration_ms, system, mic, setup, any_start);
    return SUCCEEDED(setup) && system.opened && mic.opened &&
                   system.stopped && mic.stopped &&
                   SUCCEEDED(system.error) && SUCCEEDED(mic.error) ? 0 : 2;
}
