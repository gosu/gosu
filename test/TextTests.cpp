#include <gtest/gtest.h>

#include <Gosu/Bitmap.hpp>
#include <Gosu/Text.hpp>
#include "TestHelper.hpp"

class TextTests : public testing::Test
{
public:
    /// Same as in test_text.rb: Makes the text in the "text" test case red so that it can be seen
    /// more clearly when viewed in a file browser with a white background.
    static Gosu::Bitmap make_red(Gosu::Bitmap bitmap)
    {
        for (int x = 0; x < bitmap.width(); ++x) {
            for (int y = 0; y < bitmap.height(); ++y) {
                bitmap.pixel(x, y).green = 0;
                bitmap.pixel(x, y).blue = 0;
            }
        }
        return bitmap;
    }
};

TEST_F(TextTests, edge_cases)
{
    ASSERT_THROW(Gosu::text_width(U"negative font_height", "Arial", -5), std::invalid_argument);
    ASSERT_THROW(Gosu::text_width(U"invalid flags", "Arial", 34, 255), std::invalid_argument);

    Gosu::Bitmap bitmap;
    ASSERT_THROW(Gosu::draw_text(bitmap, 0, 0, Gosu::Color::RED, //
                                 U"font_height == 0", "Arial", 0),
                 std::invalid_argument);
    ASSERT_THROW(Gosu::draw_text(bitmap, 0, 0, Gosu::Color::GREEN, //
                                 U"invalid flags", "Arial", 34, 17),
                 std::invalid_argument);

    ASSERT_THROW(Gosu::layout_markup("negative font_height", "Arial", -5), std::invalid_argument);
    ASSERT_THROW(Gosu::layout_markup("invalid flags", "Arial", 34, 0, -1, Gosu::AL_CENTER, 255),
                 std::invalid_argument);
    ASSERT_THROW(
        Gosu::layout_markup("line_spacing too small", "Arial", 34, -35, 100, Gosu::AL_CENTER, 255),
        std::invalid_argument);

    const Gosu::Bitmap empty_text = Gosu::layout_markup("", Gosu::default_font_name(), 20);
    ASSERT_EQ(empty_text.width(), 0);
    ASSERT_EQ(empty_text.height(), 0);
}

TEST_F(TextTests, text)
{
    const std::string text_with_whitespace = "$ ls\n  .\t..\tfoo\r\n  bar\tqux        ";

    const Gosu::Bitmap right_aligned = make_red(
        Gosu::layout_text(text_with_whitespace, "media/daniel.ttf", 41, 0, 139, Gosu::AL_RIGHT));
    const Gosu::Bitmap right_aligned_expected
        = Gosu::load_image_file("test_text/text-whitespace-0.png");
    ASSERT_TRUE(visible_pixels_are_equal(right_aligned, right_aligned_expected));

    const Gosu::Bitmap centered = make_red(
        Gosu::layout_text(text_with_whitespace, "media/daniel.otf", 41, 10, -1, Gosu::AL_CENTER));
    const Gosu::Bitmap centered_expected = Gosu::load_image_file("test_text/text-whitespace-1.png");
    ASSERT_TRUE(visible_pixels_are_equal(centered, centered_expected));
}

TEST_F(TextTests, markup)
{
    const std::string markup
        = "<c=ff0000><b>Bold, <u>underlined &amp; <i>italic. <c=4400ff>How <c=0f3>about</c> "
          "colors?</c></i></u>&lt;&gt;</b>";

    const Gosu::Bitmap right_aligned
        = Gosu::layout_markup(markup, "media/daniel.ttf", 41, 0, 139, Gosu::AL_RIGHT);
    const Gosu::Bitmap right_aligned_expected
        = Gosu::load_image_file("test_text/text-markup-0.png");
    ASSERT_TRUE(visible_pixels_are_equal(right_aligned, right_aligned_expected));

    const Gosu::Bitmap centered
        = Gosu::layout_markup(markup, "media/daniel.otf", 41, 10, -1, Gosu::AL_CENTER);
    const Gosu::Bitmap centered_expected //
        = Gosu::load_image_file("test_text/text-markup-1.png");
    ASSERT_TRUE(visible_pixels_are_equal(centered, centered_expected));
}

TEST_F(TextTests, whitespace_only_lines)
{
    const std::string font = "media/daniel.ttf";

    for (const auto align : {Gosu::AL_LEFT, Gosu::AL_RIGHT, Gosu::AL_CENTER, Gosu::AL_JUSTIFY}) {
        const Gosu::Bitmap single_space = Gosu::layout_text(" ", font, 20, 0, 100, align);
        ASSERT_EQ(single_space.width(), 100);
        ASSERT_EQ(single_space.height(), 20);

        const Gosu::Bitmap space_newline = Gosu::layout_text(" \n", font, 20, 0, 100, align);
        ASSERT_EQ(space_newline.width(), 100);
        ASSERT_EQ(space_newline.height(), 20);
    }

    const Gosu::Bitmap space_nl_space = Gosu::layout_text(" \n ", font, 20, 0, 100);
    ASSERT_EQ(space_nl_space.width(), 100);
    ASSERT_EQ(space_nl_space.height(), 40);

    const Gosu::Bitmap leading_ws_line = Gosu::layout_text(" \nhello", font, 20, 0, 100);
    const Gosu::Bitmap empty_leading_line = Gosu::layout_text("\nhello", font, 20, 0, 100);
    ASSERT_TRUE(visible_pixels_are_equal(leading_ws_line, empty_leading_line));

    const Gosu::Bitmap middle_ws_line = Gosu::layout_text("hello\n \nworld", font, 20, 0, 100);
    const Gosu::Bitmap middle_empty_line = Gosu::layout_text("hello\n\nworld", font, 20, 0, 100);
    ASSERT_TRUE(visible_pixels_are_equal(middle_ws_line, middle_empty_line));

    const Gosu::Bitmap trailing_ws_line = Gosu::layout_text("hello\n ", font, 20, 0, 100);
    ASSERT_EQ(trailing_ws_line.width(), 100);
    ASSERT_EQ(trailing_ws_line.height(), 40);

    const Gosu::Bitmap markup_space = Gosu::layout_markup("<b> </b>", font, 20, 0, 100);
    ASSERT_EQ(markup_space.width(), 100);
    ASSERT_EQ(markup_space.height(), 20);

    const Gosu::Bitmap markup_space_nl = Gosu::layout_markup("<b> </b>\n", font, 20, 0, 100);
    ASSERT_EQ(markup_space_nl.width(), 100);
    ASSERT_EQ(markup_space_nl.height(), 20);

    const Gosu::Bitmap unicode_space = Gosu::layout_text("\xE3\x80\x80", font, 20, 0, 100);
    ASSERT_EQ(unicode_space.width(), 100);
    ASSERT_EQ(unicode_space.height(), 20);

    // Leading spaces that cause the next word to wrap should not insert a blank line.
    const Gosu::Bitmap wrapped_indent = Gosu::layout_text("    hello", font, 20, 0, 50);
    const Gosu::Bitmap unwrapped_word = Gosu::layout_text("hello", font, 20, 0, 50);
    ASSERT_TRUE(visible_pixels_are_equal(wrapped_indent, unwrapped_word));

    // Overflowing whitespace-only line with an explicit newline should preserve the line break.
    const Gosu::Bitmap overflow_ws_nl
        = Gosu::layout_text("                    \nhi", font, 20, 0, 10);
    const Gosu::Bitmap overflow_nl = Gosu::layout_text("\nhi", font, 20, 0, 10);
    ASSERT_TRUE(visible_pixels_are_equal(overflow_ws_nl, overflow_nl));

    const Gosu::Bitmap zero_width_ws_nl = Gosu::layout_text(" \n", font, 20, 0, 0);
    ASSERT_EQ(zero_width_ws_nl.width(), 0);
    ASSERT_EQ(zero_width_ws_nl.height(), 20);

    // Multiple words separated by overflowing whitespace and newline should not add an extra line.
    const Gosu::Bitmap hi_ws_nl_hi = Gosu::layout_text("hi                    \nhi", font, 20, 0, 40);
    const Gosu::Bitmap hi_nl_hi = Gosu::layout_text("hi\nhi", font, 20, 0, 40);
    ASSERT_TRUE(visible_pixels_are_equal(hi_ws_nl_hi, hi_nl_hi));
}
