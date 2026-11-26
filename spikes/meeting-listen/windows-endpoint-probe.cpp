// VI-S2 Windows 零采集端点探针：不调用 IAudioClient::Initialize/Start。
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <audioclient.h>
#include <mmdeviceapi.h>

#include <iomanip>
#include <iostream>
#include <sstream>
#include <string>

namespace {
struct Probe {
    bool endpoint = false;
    bool client = false;
    bool mix_format = false;
    HRESULT failure = S_OK;
};

std::string hex_hresult(HRESULT value) {
    std::ostringstream out;
    out << "0x" << std::uppercase << std::hex << std::setfill('0')
        << std::setw(8) << static_cast<unsigned long>(value);
    return out.str();
}

Probe inspect(IMMDeviceEnumerator* enumerator, EDataFlow flow) {
    Probe result;
    IMMDevice* device = nullptr;
    HRESULT hr = enumerator->GetDefaultAudioEndpoint(flow, eConsole, &device);
    if (FAILED(hr)) {
        result.failure = hr;
        return result;
    }
    result.endpoint = true;
    IAudioClient* client = nullptr;
    hr = device->Activate(__uuidof(IAudioClient), CLSCTX_INPROC_SERVER, nullptr,
                          reinterpret_cast<void**>(&client));
    if (FAILED(hr)) {
        result.failure = hr;
        device->Release();
        return result;
    }
    result.client = true;
    WAVEFORMATEX* format = nullptr;
    hr = client->GetMixFormat(&format);
    if (SUCCEEDED(hr) && format != nullptr) {
        result.mix_format = true;
        CoTaskMemFree(format);
    } else {
        result.failure = FAILED(hr) ? hr : E_POINTER;
    }
    client->Release();
    device->Release();
    return result;
}

void print_bool(bool value) { std::cout << (value ? "true" : "false"); }
}  // namespace

int main() {
    HRESULT init = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    HRESULT setup = init;
    IMMDeviceEnumerator* enumerator = nullptr;
    if (SUCCEEDED(init)) {
        setup = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_INPROC_SERVER,
                                 __uuidof(IMMDeviceEnumerator),
                                 reinterpret_cast<void**>(&enumerator));
    }

    Probe render;
    Probe mic;
    if (SUCCEEDED(setup) && enumerator != nullptr) {
        render = inspect(enumerator, eRender);
        mic = inspect(enumerator, eCapture);
        enumerator->Release();
    }
    if (SUCCEEDED(init)) CoUninitialize();

    std::cout << "{\"schema_version\":\"yonder-meeting-audio-windows-endpoint-preflight/v1\","
                 "\"platform\":\"windows\",\"capture_started\":false,"
                 "\"pcm_read\":false,\"audio_saved\":false,"
                 "\"render_endpoint_available\":";
    print_bool(render.endpoint);
    std::cout << ",\"render_audio_client_available\":";
    print_bool(render.client);
    std::cout << ",\"render_mix_format_ok\":";
    print_bool(render.mix_format);
    std::cout << ",\"mic_endpoint_available\":";
    print_bool(mic.endpoint);
    std::cout << ",\"mic_audio_client_available\":";
    print_bool(mic.client);
    std::cout << ",\"mic_mix_format_ok\":";
    print_bool(mic.mix_format);
    std::cout << ",\"setup_hresult\":\"" << hex_hresult(setup)
              << "\",\"render_hresult\":\"" << hex_hresult(render.failure)
              << "\",\"mic_hresult\":\"" << hex_hresult(mic.failure)
              << "\",\"admission_ready\":false}\n";
    return SUCCEEDED(setup) && render.mix_format && mic.mix_format ? 0 : 2;
}
