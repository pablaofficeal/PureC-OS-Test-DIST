// smalltest [адрес https с HTTP/3 [verbose]]: zlib, libedit, libyuv, libvpx, nghttp3, ngtcp2, curl и математика LLVM libc.
// Собирать вместе с ladybird-src/AK/MathFunctions.cpp. Строка math совпадает с тем же расчётом на хосте.
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>
#include <AK/MathFunctions.h>
#ifdef __purec__
#include <curl/curl.h>
#include <histedit.h>
#include <libyuv.h>
#include <nghttp3/nghttp3.h>
#include <ngtcp2/ngtcp2.h>
#include <ngtcp2/ngtcp2_crypto_ossl.h>
#include <pwd.h>
#include <termcap.h>
#include <vpx/vp8cx.h>
#include <vpx/vp8dx.h>
#include <vpx/vpx_decoder.h>
#include <vpx/vpx_encoder.h>
#include <zlib.h>
#endif

static int failed;

static void check(const char *name, bool ok, const std::string &note = "")
{
    std::printf("%s %s %s\n", ok ? "PASS" : "FAIL", name, note.c_str());
    std::fflush(stdout);
    failed += !ok;
}

static void math_part()
{
    uint64_t hash = 1469598103934665603u;
    auto add = [&](auto value) {
        uint64_t bits = 0;
        std::memcpy(&bits, &value, sizeof value);
        hash = (hash ^ bits) * 1099511628211u;
    };
    for (int i = 1; i <= 100000; i++) {
        double x = i * 0.000977, s, c;
        ladybird_math_sincos(x, &s, &c);
        add(s);
        add(c);
        add(ladybird_math_exp(x / 10));
        add(ladybird_math_log(x));
        add(ladybird_math_pow(x, 1.7));
        add(ladybird_math_sinf(float(x)));
    }
    std::printf("math %016llx\n", static_cast<unsigned long long>(hash));
}

#ifdef __purec__
static void zlib_part()
{
    std::string text, packed(1 << 20, 0), back(1 << 20, 0);
    for (int i = 0; text.size() < 500000; i++)
        text += "строка " + std::to_string(i * 7919 % 1000);
    uLongf packed_size = packed.size(), back_size = back.size();
    bool ok = compress2((Bytef *)packed.data(), &packed_size, (const Bytef *)text.data(), text.size(), 9) == Z_OK
        && uncompress((Bytef *)back.data(), &back_size, (const Bytef *)packed.data(), packed_size) == Z_OK;
    back.resize(back_size);
    check("zlib", ok && back == text, zlibVersion() + (" " + std::to_string(packed_size)));
}

static void edit_part()
{
    char term[4096], area[256], *cursor = area;
    int found = tgetent(term, "xterm-256color");
    char *clear = found == 1 ? tgetstr("cl", &cursor) : nullptr;
    check("termcap", found == 1 && tgetnum("Co") == 256 && clear && clear[0] == 27);
    History *past = history_init();
    HistEvent event;
    history(past, &event, H_SETSIZE, 100);
    for (const char *line : {"раз", "два", "три"})
        history(past, &event, H_ENTER, line);
    bool ok = history(past, &event, H_PREV_STR, "два") >= 0 && !std::strcmp(event.str, "два");
    ok &= history(past, &event, H_GETSIZE) >= 0 && event.num == 3;
    history_end(past);
    check("libedit", ok);
    setpwent();
    int users = 0;
    bool root = false;
    while (passwd *user = getpwent()) {
        users++;
        root |= user->pw_uid == 0;
    }
    endpwent();
    check("getpwent", users > 0 && root, "users=" + std::to_string(users));
}

static void video_part(const char *name, vpx_codec_iface_t *encoder, vpx_codec_iface_t *decoder)
{
    const int width = 320, height = 240;
    std::vector<uint8_t> argb(width * height * 4), shown(width * height * 4);
    for (int y = 0; y < height; y++)
        for (int x = 0; x < width; x++) {
            uint8_t *pixel = &argb[(y * width + x) * 4];
            pixel[0] = uint8_t(x / 2);
            pixel[1] = uint8_t(y / 2);
            pixel[2] = uint8_t((x + y) / 4);
            pixel[3] = 255;
        }
    vpx_image_t *image = vpx_img_alloc(nullptr, VPX_IMG_FMT_I420, width, height, 32);
    libyuv::ARGBToI420(argb.data(), width * 4, image->planes[0], image->stride[0], image->planes[1], image->stride[1],
                       image->planes[2], image->stride[2], width, height);
    vpx_codec_enc_cfg_t config;
    vpx_codec_enc_config_default(encoder, &config, 0);
    config.g_w = width;
    config.g_h = height;
    config.rc_target_bitrate = 2000;
    config.g_threads = 2;
    vpx_codec_ctx_t enc, dec;
    bool ok = !vpx_codec_enc_init(&enc, encoder, &config, 0) && !vpx_codec_dec_init(&dec, decoder, nullptr, 0);
    int frames = 0;
    size_t bytes = 0;
    vpx_image_t *last = nullptr;
    for (int i = 0; ok && i <= 10; i++) {
        ok = !vpx_codec_encode(&enc, i < 10 ? image : nullptr, i, 1, 0, VPX_DL_REALTIME);
        vpx_codec_iter_t packets = nullptr;
        while (const vpx_codec_cx_pkt_t *packet = vpx_codec_get_cx_data(&enc, &packets)) {
            if (packet->kind != VPX_CODEC_CX_FRAME_PKT)
                continue;
            bytes += packet->data.frame.sz;
            ok &= !vpx_codec_decode(&dec, static_cast<const uint8_t *>(packet->data.frame.buf), unsigned(packet->data.frame.sz), nullptr, 0);
            vpx_codec_iter_t images = nullptr;
            while (vpx_image_t *got = vpx_codec_get_frame(&dec, &images)) {
                last = got;
                frames++;
            }
        }
    }
    double error = 1e9;
    if (last) {
        libyuv::I420ToARGB(last->planes[0], last->stride[0], last->planes[1], last->stride[1], last->planes[2], last->stride[2],
                           shown.data(), width * 4, width, height);
        error = 0;
        for (size_t i = 0; i < argb.size(); i++)
            error += (argb[i] - shown[i]) * (argb[i] - shown[i]);
        error /= double(argb.size());
    }
    check(name, ok && frames >= 10 && error < 30, "frames=" + std::to_string(frames) + " bytes=" + std::to_string(bytes) + " mse=" + std::to_string(error));
    vpx_codec_destroy(&enc);
    vpx_codec_destroy(&dec);
    vpx_img_free(image);
}

static size_t append(char *data, size_t size, size_t count, void *to)
{
    static_cast<std::string *>(to)->append(data, size * count);
    return size * count;
}

static void quic_part(const char *url, bool verbose)
{
    check("ngtcp2", ngtcp2_version(0) && ngtcp2_crypto_ossl_init() == 0, ngtcp2_version(0)->version_str);
    check("nghttp3", nghttp3_version(0) != nullptr, nghttp3_version(0)->version_str);
    curl_global_init(CURL_GLOBAL_DEFAULT);
    check("curl_http3", curl_version_info(CURLVERSION_NOW)->features & CURL_VERSION_HTTP3, curl_version());
    CURL *curl = curl_easy_init();
    std::string body;
    long code = 0, version = 0;
    curl_easy_setopt(curl, CURLOPT_URL, url);
    curl_easy_setopt(curl, CURLOPT_HTTP_VERSION, long(CURL_HTTP_VERSION_3ONLY));
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, append);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &body);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 20L);
    curl_easy_setopt(curl, CURLOPT_VERBOSE, long(verbose));
    if (verbose)
        curl_global_trace("all");
    CURLcode result = curl_easy_perform(curl);
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &code);
    curl_easy_getinfo(curl, CURLINFO_HTTP_VERSION, &version);
    check("https_http3", result == CURLE_OK && code == 200 && version == CURL_HTTP_VERSION_3,
          std::string(curl_easy_strerror(result)) + " code=" + std::to_string(code) + " bytes=" + std::to_string(body.size()));
    curl_easy_cleanup(curl);
}
#endif

int main(int argc, char **argv)
{
    math_part();
#ifdef __purec__
    zlib_part();
    edit_part();
    video_part("vp8", vpx_codec_vp8_cx(), vpx_codec_vp8_dx());
    video_part("vp9", vpx_codec_vp9_cx(), vpx_codec_vp9_dx());
    quic_part(argc > 1 ? argv[1] : "https://cloudflare-quic.com/", argc > 2);
#endif
    (void)argc;
    (void)argv;
    std::printf("%s\n", failed ? "FAILED" : "all passed");
    return failed != 0;
}
