#include "TextBuilder.hpp"
#include <Gosu/Text.hpp>
#include <cassert>
#include <cmath>
#include <utf8proc.h>

Gosu::WordInfo::WordInfo(const std::string& font_name, double font_height,
                         std::vector<FormattedString> parts)
{
    assert(!parts.empty());
    assert(!parts[0].text.empty());

    const auto first_character = static_cast<utf8proc_int32_t>(parts.front().text.front());
    const auto* properties = utf8proc_get_property(first_character);

    // Also check the BiDi class to filter out non-breaking spaces.
    is_whitespace = properties->category == UTF8PROC_CATEGORY_ZS
        && properties->bidi_class == UTF8PROC_BIDI_CLASS_WS;

    is_end_of_line = parts.back().text.back() == '\n';
    // Remove the trailing backspace character to avoid errors from Gosu::text_width().
    if (is_end_of_line) {
        parts.back().text.pop_back();
    }

    width = 0;
    for (const auto& part : parts) {
        assert(is_end_of_line || !part.text.empty());

        width += text_width(part.text, font_name, font_height, part.flags);
    }

    this->parts = std::move(parts);
}

enum Gosu::TextBuilder::EndOfLineReason : int
{
    LINE_TOO_LONG,
    END_OF_PARAGRAPH,
    END_OF_TEXT
};

void Gosu::TextBuilder::flush_current_line(EndOfLineReason reason)
{
    if (m_current_line.empty()) {
        if (reason == END_OF_PARAGRAPH) {
            allocate_next_line();
        }
        return;
    }

    // Remove trailing whitespace so that justifying the text across the line works.
    while (!m_current_line.empty() && m_current_line.back().is_whitespace) {
        m_current_line.pop_back();
    }

    // A line can consist solely of whitespace when it is the first line or follows a newline.
    if (m_current_line.empty()) {
        m_current_line_width = 0;
        if (reason != LINE_TOO_LONG) {
            allocate_next_line();
        }
        return;
    }

    allocate_next_line();

    double words_width = 0, whitespace_width = 0;
    for (const auto& word : m_current_line) {
        (word.is_whitespace ? whitespace_width : words_width) += word.width;
    }

    double x = 0;
    if (m_align == AL_RIGHT) {
        x = m_result.width() - words_width - whitespace_width;
    }
    else if (m_align == AL_CENTER) {
        x = (m_result.width() - words_width - whitespace_width) / 2.0;
    }

    double whitespace_factor = 1.0;
    if (m_align == AL_JUSTIFY && whitespace_width != 0 && reason == LINE_TOO_LONG) {
        whitespace_factor = (m_result.width() - words_width) / whitespace_width;
    }

    double y = (m_used_lines - 1) * (m_font_height + m_line_spacing);

    for (const auto& word : m_current_line) {
        if (word.is_whitespace) {
            x += word.width * whitespace_factor;
        }
        else {
            for (const auto& part : word.parts) {
                draw_text(m_result, x, y, part.color, part.text, m_font_name, m_font_height,
                          part.flags);
            }
            x += word.width;
        }
    }

    m_current_line.clear();
    m_current_line_width = 0;
}

void Gosu::TextBuilder::allocate_next_line()
{
    if (m_used_lines == m_allocated_lines) {
        reallocate(m_allocated_lines += 10);
    }

    ++m_used_lines;
}

void Gosu::TextBuilder::reallocate(int lines)
{
    m_allocated_lines = lines;
    double new_height
        = m_font_height * m_allocated_lines + m_line_spacing * std::max(0, m_allocated_lines - 1);
    m_result.resize(m_result.width(), std::ceil(new_height));
}

Gosu::TextBuilder::TextBuilder(const std::string& font_name, int font_height, int line_spacing,
                               int width, Alignment align)
    : m_font_name(font_name),
      m_font_height(font_height * 1.0),
      m_line_spacing(line_spacing * 1.0),
      m_align(align)
{
    // This class uses result.width() to remember its destination width, so store it in there.
    m_result.resize(width, 0);
}

Gosu::Bitmap Gosu::TextBuilder::move_into_bitmap() &&
{
    flush_current_line(END_OF_TEXT);

    // Shrink to fit the currently used height.
    reallocate(m_used_lines);
    return std::move(m_result);
}

void Gosu::TextBuilder::feed_word(std::vector<FormattedString> word)
{
    WordInfo new_word(m_font_name, m_font_height, std::move(word));

    if (m_current_line_width + new_word.width > m_result.width()) {
        // Can't fit it on the same line as before, so flush the last line before adding the word to
        // the next line.
        const int lines_before = m_used_lines;
        flush_current_line(LINE_TOO_LONG);

        if (new_word.is_whitespace) {
            // Preserve the explicit line break if no line was emitted above.
            if (new_word.is_end_of_line && m_used_lines == lines_before) {
                flush_current_line(END_OF_PARAGRAPH);
            }
            // Do not wrap trailing whitespace onto the start of the next line - discard this word.
            return;
        }
    }

    m_current_line.emplace_back(new_word);
    m_current_line_width += new_word.width * 1.0;

    if (new_word.is_end_of_line) {
        flush_current_line(END_OF_PARAGRAPH);
    }
}
