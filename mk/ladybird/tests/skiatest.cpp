// skiatest шрифт.ttf [картинка.ppm]: рисование Skia на процессоре. Суммы сравниваются с тем же тестом на хосте.
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <string>
#include <core/SkBitmap.h>
#include <core/SkCanvas.h>
#include <core/SkColorSpace.h>
#include <core/SkFont.h>
#include <core/SkFontMgr.h>
#include <core/SkImage.h>
#include <core/SkPaint.h>
#include <core/SkPathBuilder.h>
#include <core/SkSurface.h>
#include <core/SkTypeface.h>
#include <effects/SkGradient.h>
#include <effects/SkImageFilters.h>
#include <effects/SkRuntimeEffect.h>
#include <pathops/SkPathOps.h>
#include <ports/SkFontMgr_empty.h>

static int failed;
static SkBitmap sheet;

static void check(const char *name, bool ok, const std::string &note = "")
{
    std::printf("%s %s %s\n", ok ? "PASS" : "FAIL", name, note.c_str());
    std::fflush(stdout);
    failed += !ok;
}

static std::string sum(const SkIRect &area)
{
    uint64_t hash = 1469598103934665603u;
    for (int y = area.top(); y < area.bottom(); y++)
        for (int x = area.left(); x < area.right(); x++)
            hash = (hash ^ sheet.getColor(x, y)) * 1099511628211u;
    char text[32];
    std::snprintf(text, sizeof text, "%016llx", static_cast<unsigned long long>(hash));
    return text;
}

static bool near(int x, int y, SkColor want, int slack)
{
    SkColor got = sheet.getColor(x, y);
    auto close = [&](int a, int b) { return a - b <= slack && b - a <= slack; };
    return close(SkColorGetR(got), SkColorGetR(want)) && close(SkColorGetG(got), SkColorGetG(want)) && close(SkColorGetB(got), SkColorGetB(want));
}

int main(int argc, char **argv)
{
    sheet.allocPixels(SkImageInfo::MakeN32Premul(400, 300, SkColorSpace::MakeSRGB()));
    auto surface = SkSurfaces::WrapPixels(sheet.pixmap());
    check("surface", surface != nullptr);
    if (!surface)
        return 1;
    SkCanvas *canvas = surface->getCanvas();
    canvas->clear(SK_ColorWHITE);

    SkPaint paint;
    paint.setAntiAlias(true);
    paint.setColor(SK_ColorRED);
    canvas->drawCircle(50, 50, 40, paint);
    int soft = 0;
    for (int x = 0; x < 100; x++)
        for (int y = 0; y < 100; y++)
            soft += sheet.getColor(x, y) != SK_ColorRED && sheet.getColor(x, y) != SK_ColorWHITE;
    check("circle_aa", near(50, 50, SK_ColorRED, 0) && near(2, 2, SK_ColorWHITE, 0) && soft > 100, sum(SkIRect::MakeLTRB(0, 0, 100, 100)));

    SkPoint ends[] = {{100, 0}, {200, 0}};
    SkColor4f colors[] = {SkColors::kBlack, SkColors::kWhite};
    SkPaint fill;
    fill.setShader(SkShaders::LinearGradient(ends, SkGradient(SkGradient::Colors(colors, SkTileMode::kClamp), {})));
    canvas->drawRect(SkRect::MakeLTRB(100, 0, 200, 100), fill);
    check("gradient", near(150, 50, SkColorSetRGB(128, 128, 128), 3) && near(101, 50, SK_ColorBLACK, 5) && near(198, 50, SK_ColorWHITE, 5),
          sum(SkIRect::MakeLTRB(100, 0, 200, 100)));

    SkPaint blur;
    blur.setColor(SK_ColorBLUE);
    blur.setImageFilter(SkImageFilters::Blur(6, 6, nullptr));
    canvas->drawRect(SkRect::MakeLTRB(230, 30, 270, 70), blur);
    SkColor edge = sheet.getColor(230, 50);
    check("blur", SkColorGetR(edge) > 90 && SkColorGetR(edge) < 165 && SkColorGetR(sheet.getColor(250, 50)) < 10,
          sum(SkIRect::MakeLTRB(200, 0, 300, 100)));

    auto effect = SkRuntimeEffect::MakeForShader(SkString("half4 main(float2 p) { return half4(half(fract(p.x / 20)), half(step(50, p.y)), 0, 1); }"));
    check("sksl_compile", effect.effect != nullptr, effect.errorText.c_str());
    if (effect.effect) {
        SkPaint shader;
        shader.setShader(effect.effect->makeShader(nullptr, {}));
        canvas->drawRect(SkRect::MakeLTRB(300, 0, 400, 100), shader);
        check("sksl_draw", near(310, 20, SkColorSetRGB(134, 0, 0), 4) && near(310, 80, SkColorSetRGB(134, 255, 0), 4),
              sum(SkIRect::MakeLTRB(300, 0, 400, 100)));
    }

    SkPath big = SkPathBuilder().addCircle(50, 150, 40).detach(), hole = SkPathBuilder().addCircle(50, 150, 20).detach();
    auto ring = Op(big, hole, kDifference_SkPathOp);
    paint.setColor(SK_ColorGREEN);
    if (ring)
        canvas->drawPath(*ring, paint);
    check("pathops", ring && near(50, 150, SK_ColorWHITE, 0) && near(20, 150, SK_ColorGREEN, 0), sum(SkIRect::MakeLTRB(0, 100, 100, 200)));

    auto picture = surface->makeImageSnapshot(SkIRect::MakeLTRB(0, 0, 100, 100));
    if (picture)
        canvas->drawImageRect(picture, SkRect::MakeLTRB(120, 120, 180, 180), SkSamplingOptions(SkFilterMode::kLinear, SkMipmapMode::kLinear));
    check("image_scale", picture && near(150, 150, SK_ColorRED, 1), sum(SkIRect::MakeLTRB(100, 100, 200, 200)));

    if (argc > 1) {
        auto fonts = SkFontMgr_New_Custom_Empty();
        auto face = fonts ? fonts->makeFromFile(argv[1]) : nullptr;
        check("font_load", face != nullptr);
        if (face) {
            SkFont font(face, 32);
            font.setEdging(SkFont::Edging::kAntiAlias);
            std::string text = "Привет, Ladybird!";
            paint.setColor(SK_ColorBLACK);
            canvas->drawString(text.c_str(), 20, 250, font, paint);
            int ink = 0;
            for (int x = 0; x < 400; x++)
                for (int y = 215; y < 265; y++)
                    ink += sheet.getColor(x, y) != SK_ColorWHITE;
            float width = font.measureText(text.data(), text.size(), SkTextEncoding::kUTF8);
            check("text", ink > 1500 && width > 200 && width < 380,
                  "ink=" + std::to_string(ink) + " width=" + std::to_string(width) + " " + sum(SkIRect::MakeLTRB(0, 200, 400, 300)));
        }
    }

    if (argc > 2)
        if (FILE *out = std::fopen(argv[2], "wb")) {
            std::fprintf(out, "P6\n%d %d\n255\n", sheet.width(), sheet.height());
            for (int y = 0; y < sheet.height(); y++)
                for (int x = 0; x < sheet.width(); x++) {
                    SkColor color = sheet.getColor(x, y);
                    unsigned char rgb[] = {uint8_t(SkColorGetR(color)), uint8_t(SkColorGetG(color)), uint8_t(SkColorGetB(color))};
                    std::fwrite(rgb, 1, 3, out);
                }
            std::fclose(out);
        }

    auto screen = SkSurfaces::Raster(SkImageInfo::MakeN32Premul(1920, 1080));
    auto start = std::chrono::steady_clock::now();
    for (int i = 0; i < 30; i++) {
        screen->getCanvas()->drawRect(SkRect::MakeWH(1920, 1080), fill);
        screen->getCanvas()->drawCircle(960, 540, 400, paint);
    }
    std::chrono::duration<double, std::milli> spent = std::chrono::steady_clock::now() - start;
    std::printf("speed: %.2f ms per 1920x1080 frame\n%s\n", spent.count() / 30, failed ? "FAILED" : "all passed");
    return failed != 0;
}
