#include <gtest/gtest.h>

#include <Gosu/Utility.hpp>
#include "../ffi/Gosu.h"

class FFITests : public testing::Test
{
};

TEST_F(FFITests, UserLanguages)
{
    std::vector<std::string> ffi_languages;

    Gosu_user_languages(
        [](void* context, const char* language) {
            static_cast<decltype(ffi_languages)*>(context)->emplace_back(language);
        },
        &ffi_languages);

    ASSERT_EQ(ffi_languages, Gosu::user_languages());
    ASSERT_EQ(nullptr, Gosu_last_error());
}

TEST_F(FFITests, ImageNotFoundError)
{
    Gosu_Image* image = Gosu_Image_create("/does/not/exist", 0);
    ASSERT_EQ(nullptr, image);
    ASSERT_NE(nullptr, Gosu_last_error());
    // Confirm that the error message is helpful and contains the path that could not be opened.
    const std::string error_message = Gosu_last_error();
    ASSERT_NE(std::string::npos, error_message.find("/does/not/exist"));
}

TEST_F(FFITests, TextInputClamp)
{
    Gosu_TextInput* input = Gosu_TextInput_create();
    ASSERT_NE(nullptr, input);

    Gosu_TextInput_set_text(input, "abc");
    Gosu_TextInput_set_caret_pos(input, -1);
    ASSERT_EQ(3, Gosu_TextInput_caret_pos(input));
    Gosu_TextInput_insert_text(input, "x");
    ASSERT_STREQ("abcx", Gosu_TextInput_text(input));

    Gosu_TextInput_set_text(input, "abc");
    Gosu_TextInput_set_selection_start(input, -1);
    ASSERT_EQ(3, Gosu_TextInput_selection_start(input));
    Gosu_TextInput_insert_text(input, "y");
    ASSERT_STREQ("abcy", Gosu_TextInput_text(input));

    Gosu_TextInput_destroy(input);
    ASSERT_EQ(nullptr, Gosu_last_error());
}
