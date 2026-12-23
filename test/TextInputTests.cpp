#include <gtest/gtest.h>

#include <Gosu/TextInput.hpp>
#include <limits>

class TextInputTests : public testing::Test
{
};

TEST_F(TextInputTests, clamp_caret_pos_and_selection_start)
{
    const unsigned max_unsigned = std::numeric_limits<unsigned>::max();

    Gosu::TextInput input;
    ASSERT_EQ(input.caret_pos(), 0u);
    ASSERT_EQ(input.selection_start(), 0u);

    // Clamping on empty text.
    input.set_caret_pos(100);
    input.set_selection_start(max_unsigned);
    ASSERT_EQ(input.caret_pos(), 0u);
    ASSERT_EQ(input.selection_start(), 0u);

    // Clamping caret_pos beyond text length before insert_text (issue #706).
    input.set_text("abc");
    input.set_caret_pos(100);
    ASSERT_EQ(input.caret_pos(), 3u);
    input.insert_text("x");
    ASSERT_EQ(input.text(), "abcx");
    ASSERT_EQ(input.caret_pos(), 4u);
    ASSERT_EQ(input.selection_start(), 4u);

    // Clamping caret_pos at UINT_MAX before insert_text.
    input.set_text("abc");
    input.set_caret_pos(max_unsigned);
    ASSERT_EQ(input.caret_pos(), 3u);
    input.insert_text("x");
    ASSERT_EQ(input.text(), "abcx");
    ASSERT_EQ(input.caret_pos(), 4u);
    ASSERT_EQ(input.selection_start(), 4u);

    // Clamping selection_start beyond text length before insert_text.
    input.set_text("abc");
    input.set_selection_start(100);
    ASSERT_EQ(input.selection_start(), 3u);
    input.insert_text("x");
    ASSERT_EQ(input.text(), "abcx");
    ASSERT_EQ(input.caret_pos(), 4u);
    ASSERT_EQ(input.selection_start(), 4u);

    // Clamping selection_start at UINT_MAX before delete_forward.
    input.set_text("abc");
    input.set_selection_start(max_unsigned);
    ASSERT_EQ(input.selection_start(), 3u);
    input.delete_forward();
    ASSERT_EQ(input.text(), "abc");
    ASSERT_EQ(input.caret_pos(), 3u);
    ASSERT_EQ(input.selection_start(), 3u);

    // Clamping caret_pos beyond text length before delete_backward.
    input.set_text("abc");
    input.set_caret_pos(100);
    ASSERT_EQ(input.caret_pos(), 3u);
    input.delete_backward();
    ASSERT_EQ(input.text(), "ab");
    ASSERT_EQ(input.caret_pos(), 2u);
    ASSERT_EQ(input.selection_start(), 2u);

    // Clamping uses UTF-8 byte length.
    input.set_text("\xc3\xa4"); // "ä" (2 bytes)
    input.set_caret_pos(100);
    input.set_selection_start(100);
    ASSERT_EQ(input.caret_pos(), 2u);
    ASSERT_EQ(input.selection_start(), 2u);

    // Valid in-range positions and selections continue to work unchanged.
    input.set_text("abc");
    input.set_caret_pos(1);
    input.set_selection_start(2);
    ASSERT_EQ(input.caret_pos(), 1u);
    ASSERT_EQ(input.selection_start(), 2u);
    input.insert_text("X");
    ASSERT_EQ(input.text(), "aXc");
    ASSERT_EQ(input.caret_pos(), 2u);
    ASSERT_EQ(input.selection_start(), 2u);
}
