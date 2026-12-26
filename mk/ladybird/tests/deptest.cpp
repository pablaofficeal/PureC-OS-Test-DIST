// Проверка зависимостей Ladybird внутри PureC OS. deptest [файл.avif [адрес https]]
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <string>
#include <vector>
#include <avif/avif.h>
#include <brotli/decode.h>
#include <brotli/encode.h>
#include <curl/curl.h>
#include <fast_float/fast_float.h>
#include <jpeglib.h>
#include <libpsl.h>
#include <openssl/evp.h>
#include <opus/opus.h>
#include <png.h>
#include <simdutf.h>
#include <sqlite3.h>
#include <webp/decode.h>
#include <webp/encode.h>
#include <zmij.h>
#include <zstd.h>

static int failed;
static void check(const char *name, bool ok, const std::string &note = "")
{
    std::printf("%s %s %s\n", ok ? "PASS" : "FAIL", name, note.c_str());
    std::fflush(stdout);
    failed += !ok;
}

static std::vector<unsigned char> picture(int width, int height)
{
    std::vector<unsigned char> rgb(width * height * 3);
    for (int y = 0; y < height; y++)
        for (int x = 0; x < width; x++) {
            rgb[(y * width + x) * 3] = x;
            rgb[(y * width + x) * 3 + 1] = y;
            rgb[(y * width + x) * 3 + 2] = (x + y) / 2;
        }
    return rgb;
}

static double difference(const unsigned char *a, const unsigned char *b, size_t size)
{
    double sum = 0;
    for (size_t i = 0; i < size; i++)
        sum += std::abs(a[i] - b[i]);
    return sum / size;
}

static size_t append(char *data, size_t size, size_t count, void *out)
{
    static_cast<std::string *>(out)->append(data, size * count);
    return size * count;
}

int main(int argc, char **argv)
{
    constexpr int W = 200, H = 120;
    auto rgb = picture(W, H);
    std::string text;
    for (int i = 0; i < 20000; i++)
        text += "PureC " + std::to_string(i * i % 977);

    std::string packed(ZSTD_compressBound(text.size()), 0), back(text.size(), 0);
    size_t n = ZSTD_compress(packed.data(), packed.size(), text.data(), text.size(), 5);
    ZSTD_decompress(back.data(), back.size(), packed.data(), n);
    check("zstd", back == text, std::to_string(n));

    std::string br(BrotliEncoderMaxCompressedSize(text.size()), 0);
    size_t br_size = br.size(), out_size = text.size();
    BrotliEncoderCompress(5, 22, BROTLI_MODE_TEXT, text.size(), (const uint8_t *)text.data(), &br_size, (uint8_t *)br.data());
    back.assign(text.size(), 0);
    BrotliDecoderDecompress(br_size, (const uint8_t *)br.data(), &out_size, (uint8_t *)back.data());
    check("brotli", back == text, std::to_string(br_size));

    {
        jpeg_error_mgr error;
        jpeg_compress_struct c{};
        c.err = jpeg_std_error(&error);
        jpeg_create_compress(&c);
        unsigned char *data = nullptr;
        unsigned long size = 0;
        jpeg_mem_dest(&c, &data, &size);
        c.image_width = W;
        c.image_height = H;
        c.input_components = 3;
        c.in_color_space = JCS_RGB;
        jpeg_set_defaults(&c);
        jpeg_set_quality(&c, 95, TRUE);
        jpeg_start_compress(&c, TRUE);
        while (c.next_scanline < c.image_height) {
            JSAMPROW row = &rgb[c.next_scanline * W * 3];
            jpeg_write_scanlines(&c, &row, 1);
        }
        jpeg_finish_compress(&c);
        jpeg_destroy_compress(&c);
        jpeg_decompress_struct d{};
        d.err = jpeg_std_error(&error);
        jpeg_create_decompress(&d);
        jpeg_mem_src(&d, data, size);
        jpeg_read_header(&d, TRUE);
        jpeg_start_decompress(&d);
        std::vector<unsigned char> out(W * H * 3);
        while (d.output_scanline < d.output_height) {
            JSAMPROW row = &out[d.output_scanline * W * 3];
            jpeg_read_scanlines(&d, &row, 1);
        }
        jpeg_finish_decompress(&d);
        jpeg_destroy_decompress(&d);
        check("jpeg", difference(rgb.data(), out.data(), out.size()) < 3, std::to_string(size));
        std::free(data);
    }
    {
        uint8_t *data = nullptr;
        size_t size = WebPEncodeLosslessRGB(rgb.data(), W, H, W * 3, &data);
        int w = 0, h = 0;
        uint8_t *out = WebPDecodeRGB(data, size, &w, &h);
        check("webp", out && w == W && h == H && !std::memcmp(out, rgb.data(), rgb.size()), std::to_string(size));
        WebPFree(out);
        WebPFree(data);
    }
    {
        png_image image{};
        image.version = PNG_IMAGE_VERSION;
        image.width = W;
        image.height = H;
        image.format = PNG_FORMAT_RGB;
        png_alloc_size_t size = PNG_IMAGE_PNG_SIZE_MAX(image);
        std::vector<unsigned char> data(size), out(rgb.size());
        bool ok = png_image_write_to_memory(&image, data.data(), &size, 0, rgb.data(), 0, nullptr);
        png_image again{};
        again.version = PNG_IMAGE_VERSION;
        ok = ok && png_image_begin_read_from_memory(&again, data.data(), size);
        again.format = PNG_FORMAT_RGB;
        ok = ok && png_image_finish_read(&again, nullptr, out.data(), 0, nullptr);
        check("png", ok && out == rgb, std::to_string(size));
    }
    if (argc > 1) {
        avifDecoder *decoder = avifDecoderCreate();
        avifImage *image = avifImageCreateEmpty();
        avifResult result = avifDecoderReadFile(decoder, image, argv[1]);
        unsigned long sum = 5381;
        if (result == AVIF_RESULT_OK)
            for (unsigned y = 0; y < image->height; y++)
                for (unsigned x = 0; x < image->width; x++)
                    sum = sum * 33 + image->yuvPlanes[0][y * image->yuvRowBytes[0] + x];
        char note[64];
        std::snprintf(note, sizeof(note), "%ux%u %lx", image->width, image->height, sum);
        check("avif_dav1d", result == AVIF_RESULT_OK, note);
        avifImageDestroy(image);
        avifDecoderDestroy(decoder);
    }
    {
        int error = 0;
        OpusEncoder *encoder = opus_encoder_create(48000, 1, OPUS_APPLICATION_AUDIO, &error);
        OpusDecoder *decoder = opus_decoder_create(48000, 1, &error);
        std::vector<opus_int16> in(960), out(960);
        unsigned char data[1500];
        double power = 0;
        int size = 0;
        for (int frame = 0; frame < 20; frame++) {
            for (int i = 0; i < 960; i++)
                in[i] = (opus_int16)(8000 * std::sin(2 * M_PI * 440 * (frame * 960 + i) / 48000));
            size = opus_encode(encoder, in.data(), 960, data, sizeof(data));
            opus_decode(decoder, data, size, out.data(), 960, 0);
        }
        for (auto sample : out)
            power += (double)sample * sample;
        double level = std::sqrt(power / out.size());
        check("opus", size > 0 && std::abs(level - 5657) < 600, std::to_string(level));
        opus_encoder_destroy(encoder);
        opus_decoder_destroy(decoder);
    }
    {
        sqlite3 *db = nullptr;
        std::string answer;
        std::remove("deptest.db");
        sqlite3_open("deptest.db", &db);
        int rc = sqlite3_exec(db, "create virtual table t using fts5(body); insert into t values('быстрый браузер'),('медленный'); "
                                  "select count(*) || ':' || round(avg(length(body)), 2) from t where t match 'браузер';",
                              [](void *out, int, char **values, char **) { *static_cast<std::string *>(out) = values[0]; return 0; },
                              &answer, nullptr);
        sqlite3_close(db);
        std::remove("deptest.db");
        check("sqlite_fts5", rc == SQLITE_OK && answer == "1:15.0", answer);
    }
    {
        std::string source = "Привет, 世界 🚀";
        std::u16string wide(source.size(), 0);
        size_t units = simdutf::convert_utf8_to_utf16le(source.data(), source.size(), wide.data());
        check("simdutf", units == 13 && simdutf::validate_utf8(source.data(), source.size()),
              std::string(simdutf::get_active_implementation()->name()));
    }
    {
        double value = 0;
        std::string number = "2.2250738585072011e-308";
        fast_float::from_chars(number.data(), number.data() + number.size(), value);
        char buffer[64]{};
        zmij::write(buffer, sizeof(buffer), 0.1 + 0.2);
        check("fast_float_zmij", value == 2.2250738585072011e-308 && !std::strcmp(buffer, "0.30000000000000004"), buffer);
    }
    {
        const psl_ctx_t *psl = psl_builtin();
        const char *domain = psl ? psl_registrable_domain(psl, "www.news.example.co.uk") : nullptr;
        check("psl", domain && !std::strcmp(domain, "example.co.uk"), domain ? domain : "");
    }
    {
        unsigned char digest[32];
        unsigned size = 0;
        EVP_Digest("abc", 3, digest, &size, EVP_sha256(), nullptr);
        check("openssl_sha256", size == 32 && digest[0] == 0xba && digest[31] == 0xad);
    }
    curl_global_init(CURL_GLOBAL_DEFAULT);
    CURL *curl = curl_easy_init();
    std::string body;
    long code = 0, version = 0;
    curl_easy_setopt(curl, CURLOPT_URL, argc > 2 ? argv[2] : "https://kernel.org/");
    curl_easy_setopt(curl, CURLOPT_ACCEPT_ENCODING, "");
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, append);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &body);
    curl_easy_setopt(curl, CURLOPT_TIMEOUT, 20L);
    curl_easy_setopt(curl, CURLOPT_FOLLOWLOCATION, 1L);
    CURLcode rc = curl_easy_perform(curl);
    curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &code);
    curl_easy_getinfo(curl, CURLINFO_HTTP_VERSION, &version);
    check("https_http2", rc == CURLE_OK && code == 200 && version == CURL_HTTP_VERSION_2_0 && body.find("</html>") != body.npos,
          std::string(curl_easy_strerror(rc)) + " code=" + std::to_string(code) + " http=" + std::to_string(version));
    curl_easy_cleanup(curl);
    std::printf("%s\n", failed ? "FAILED" : "all passed");
    return failed != 0;
}
