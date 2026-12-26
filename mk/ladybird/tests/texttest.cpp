// texttest шрифт.ttf: ICU, FreeType, HarfBuzz и Fontconfig вместе. Вывод сравнивается с тем же тестом на хосте.
#include <cstdio>
#include <memory>
#include <string>
#include <vector>
#include <fontconfig/fontconfig.h>
#include <ft2build.h>
#include FT_FREETYPE_H
#include <harfbuzz/hb-ft.h>
#include <harfbuzz/hb-icu.h>
#include <harfbuzz/hb.h>
#include <unicode/brkiter.h>
#include <unicode/coll.h>
#include <unicode/datefmt.h>
#include <unicode/locid.h>
#include <unicode/normalizer2.h>
#include <unicode/numberformatter.h>
#include <unicode/ubidi.h>
#include <unicode/unistr.h>

static std::string utf8(const icu::UnicodeString &text)
{
    std::string out;
    text.toUTF8String(out);
    return out;
}

static void icu_part()
{
    UErrorCode status = U_ZERO_ERROR;
    icu::Locale ru("ru_RU"), tr("tr_TR");
    std::printf("upper: %s\n", utf8(icu::UnicodeString::fromUTF8("привет, straße").toUpper(ru)).c_str());
    std::printf("turkish: %s\n", utf8(icu::UnicodeString::fromUTF8("title").toUpper(tr)).c_str());
    auto nfc = icu::Normalizer2::getNFCInstance(status);
    std::printf("nfc: %d\n", nfc->normalize(icu::UnicodeString::fromUTF8("йё"), status).length());
    std::unique_ptr<icu::Collator> collator(icu::Collator::createInstance(ru, status));
    std::vector<icu::UnicodeString> words;
    for (auto word : {"ёлка", "яблоко", "жук", "Ель", "ежик", "арбуз"})
        words.push_back(icu::UnicodeString::fromUTF8(word));
    for (size_t i = 0; i < words.size(); i++)
        for (size_t j = i + 1; j < words.size(); j++)
            if (collator->compare(words[j], words[i], status) == UCOL_LESS)
                std::swap(words[i], words[j]);
    std::printf("sort:");
    for (auto &word : words)
        std::printf(" %s", utf8(word).c_str());
    for (const char *sample : {"Мама мыла раму. Она устала!", "今天天气很好我们去公园", "สวัสดีครับผม"}) {
        auto text = icu::UnicodeString::fromUTF8(sample);
        std::unique_ptr<icu::BreakIterator> breaks(icu::BreakIterator::createWordInstance(icu::Locale::getRoot(), status));
        breaks->setText(text);
        std::printf("\nbreaks:");
        for (int at = breaks->first(); at != icu::BreakIterator::DONE; at = breaks->next())
            std::printf(" %d", at);
    }
    std::printf("\nnumber: %s\n", utf8(icu::number::NumberFormatter::withLocale(ru).unit(icu::CurrencyUnit(u"RUB", status))
        .formatDouble(1234567.891, status).toString(status)).c_str());
    auto mixed = icu::UnicodeString::fromUTF8("abc שלום 123");
    UBiDi *bidi = ubidi_open();
    ubidi_setPara(bidi, mixed.getBuffer(), mixed.length(), UBIDI_DEFAULT_LTR, nullptr, &status);
    std::printf("bidi runs: %d\n", ubidi_countRuns(bidi, &status));
    ubidi_close(bidi);
    std::printf("icu status: %s\n", u_errorName(status));
}

static void font_part(const char *path)
{
    FT_Library library;
    FT_Face face;
    if (FT_Init_FreeType(&library) || FT_New_Face(library, path, 0, &face)) {
        std::printf("freetype: cannot open %s\n", path);
        return;
    }
    FT_Set_Pixel_Sizes(face, 0, 32);
    std::printf("face: %s %s glyphs=%ld\n", face->family_name, face->style_name, face->num_glyphs);
    hb_font_t *font = hb_ft_font_create_referenced(face);
    for (const char *sample : {"AVATAR Wo fi", "Привет, мир", "السلام عليكم", "שלום"}) {
        hb_buffer_t *buffer = hb_buffer_create();
        hb_buffer_set_unicode_funcs(buffer, hb_icu_get_unicode_funcs());
        hb_buffer_add_utf8(buffer, sample, -1, 0, -1);
        hb_buffer_guess_segment_properties(buffer);
        hb_shape(font, buffer, nullptr, 0);
        unsigned count;
        auto infos = hb_buffer_get_glyph_infos(buffer, &count);
        auto positions = hb_buffer_get_glyph_positions(buffer, &count);
        std::printf("shape:");
        unsigned long ink = 5381;
        for (unsigned i = 0; i < count; i++) {
            std::printf(" %u+%d", infos[i].codepoint, positions[i].x_advance);
            if (FT_Load_Glyph(face, infos[i].codepoint, FT_LOAD_RENDER | FT_LOAD_NO_HINTING))
                continue;
            auto &bitmap = face->glyph->bitmap;
            for (unsigned y = 0; y < bitmap.rows; y++)
                for (unsigned x = 0; x < bitmap.width; x++)
                    ink = ink * 33 + bitmap.buffer[y * bitmap.pitch + x];
        }
        std::printf(" ink=%lx\n", ink);
        hb_buffer_destroy(buffer);
    }
    hb_font_destroy(font);
    FT_Done_Face(face);
    FT_Done_FreeType(library);
}

static void fontconfig_part(const char *path)
{
    FcConfig *config = FcConfigCreate();
    std::printf("fontconfig add: %d\n", FcConfigAppFontAddFile(config, reinterpret_cast<const FcChar8 *>(path)));
    FcPattern *pattern = FcNameParse(reinterpret_cast<const FcChar8 *>("sans:lang=ru:size=12"));
    FcConfigSubstitute(config, pattern, FcMatchPattern);
    FcDefaultSubstitute(pattern);
    FcResult result;
    FcPattern *match = FcFontMatch(config, pattern, &result);
    FcChar8 *family = nullptr;
    if (match)
        FcPatternGetString(match, FC_FAMILY, 0, &family);
    std::printf("fontconfig match: %s\n", family ? reinterpret_cast<const char *>(family) : "none");
    if (match)
        FcPatternDestroy(match);
    FcPatternDestroy(pattern);
    FcConfigDestroy(config);
}

int main(int argc, char **argv)
{
    icu_part();
    if (argc > 1) {
        font_part(argv[1]);
        fontconfig_part(argv[1]);
    }
    std::printf("done\n");
}
