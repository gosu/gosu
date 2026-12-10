#include <Gosu/Platform.hpp>
#if !defined(GOSU_IS_IPHONE)

#include <Gosu/Input.hpp>
#include <Gosu/TextInput.hpp>
#include <Gosu/Utility.hpp>

#include <SDL3/SDL.h>
#include <utf8proc.h>

#include <cstdlib>
#include <algorithm>
#include <array>
#include <stdexcept>
using namespace std;

static void require_sdl_video()
{
    // Don't bother shutting down the SDL video subsystem because OpenGLContext.cpp keeps it alive
    // forever as well, and it is hard to know when to free things in a Ruby C extension.
    static const int initialized = SDL_Init(SDL_INIT_VIDEO);
    if (initialized < 0) {
        throw std::runtime_error(SDL_GetError());
    }
}

static const unsigned NUM_BUTTONS_PER_GAMEPAD =
    (Gosu::GP_RANGE_END - Gosu::GP_RANGE_BEGIN + 1 - 4) / (Gosu::NUM_GAMEPADS + 1) - 3;
static const unsigned NUM_AXES_PER_GAMEPAD = Gosu::NUM_AXES / (Gosu::NUM_GAMEPADS + 1);
static const unsigned NUM_BUTTONS = Gosu::GP_RANGE_END + 1;

static array<bool, NUM_BUTTONS> button_states = {false};
static array<double, NUM_AXES_PER_GAMEPAD * (Gosu::NUM_GAMEPADS + 1)> axis_states = {0.0};
static vector<shared_ptr<SDL_Joystick>> open_joysticks;
static vector<shared_ptr<SDL_Gamepad>> open_game_controllers;
// Stores joystick instance id or -1 if empty
static array<int, Gosu::NUM_GAMEPADS> gamepad_slots = {-1, -1, -1, -1};
// Touches currently being tracked
static Gosu::Touches open_touches;

struct Gosu::Input::Impl : private Gosu::Noncopyable
{
    struct InputEvent
    {
        enum {
            ButtonUp,
            ButtonDown,
            GamepadConnected,
            GamepadDisconnected,
            TouchBegan,
            TouchMoved,
            TouchEnded,
            TouchCancelled
        } type;
        int id = -1;
        int gamepad_instance_id = -1;
        Touch touch;
    };

    Input& input;
    SDL_Window* window;

    int window_width, window_height;

    TextInput* text_input = nullptr;
    double mouse_x, mouse_y;
    double mouse_scale_x = 1;
    double mouse_scale_y = 1;
    double mouse_offset_x = 0;
    double mouse_offset_y = 0;

    Impl(Input& input, SDL_Window* window)
    : input(input), window(window)
    {
        require_sdl_video();

        SDL_InitSubSystem(SDL_INIT_GAMEPAD);
    }

    ~Impl()
    {
        open_joysticks.clear();
        open_game_controllers.clear();
        open_touches.clear();

        SDL_QuitSubSystem(SDL_INIT_GAMEPAD);
    }

    void update_mouse_position()
    {
        float x, y;
        int window_x, window_y;
        SDL_GetWindowPosition(window, &window_x, &window_y);
        SDL_GetGlobalMouseState(&x, &y);
        mouse_x = x - window_x;
        mouse_y = y - window_y;
    }

    void set_mouse_position(double x, double y)
    {
        SDL_WarpMouseInWindow(window, //
                              (x - mouse_offset_x) / mouse_scale_x,
                              (y - mouse_offset_y) / mouse_scale_y);

    #if !defined(GOSU_IS_X)
        // On systems where we have a working GetGlobalMouseState, we can warp the mouse and
        // retrieve its position directly afterwards.
        update_mouse_position();
    #else
        // Otherwise, we have to assume that setting the position worked, because if we update the
        // mouse position now, we'll get the previous position.
        mouse_x = x, mouse_y = y;
    #endif
    }

    bool feed_sdl_event(const SDL_Event* e)
    {
        switch (e->type) {
            case SDL_EVENT_KEY_DOWN:
            case SDL_EVENT_KEY_UP: {
                if (e->key.repeat == 0 && e->key.scancode <= static_cast<int>(KB_RANGE_END)) {
                    enqueue_event(e->key.scancode, e->type == SDL_EVENT_KEY_DOWN);
                    return true;
                }
                break;
            }
            case SDL_EVENT_MOUSE_BUTTON_DOWN:
            case SDL_EVENT_MOUSE_BUTTON_UP: {
                // ignore "virtual" mouse events from touches
                // https://wiki.libsdl.org/SDL3/CategoryTouch
                if (e->button.which == SDL_TOUCH_MOUSEID) break;

                if (e->button.button >= 1 && e->button.button <= 3) {
                    enqueue_event(MS_LEFT + e->button.button - 1, e->type == SDL_EVENT_MOUSE_BUTTON_DOWN);
                    return true;
                }
                break;
            }
            case SDL_EVENT_MOUSE_WHEEL: {
                if (e->wheel.y > 0) {
                    enqueue_event(MS_WHEEL_UP, true);
                    enqueue_event(MS_WHEEL_UP, false);
                    return true;
                }
                else if (e->wheel.y < 0) {
                    enqueue_event(MS_WHEEL_DOWN, true);
                    enqueue_event(MS_WHEEL_DOWN, false);
                    return true;
                }
                break;
            }
            case SDL_EVENT_JOYSTICK_ADDED: {
                if (available_gamepad_slot_index() == -1) {
                    break;
                }
                int gamepad_slot = -1;
                int joystick_instance_id = -1;
                int i = e->jdevice.which; // SDL3 instance_id

                if (SDL_IsGamepad(i)) {
                    if (SDL_Gamepad *gamepad = SDL_OpenGamepad(i)) {
                        gamepad_slot = available_gamepad_slot_index();
                        joystick_instance_id = SDL_GetJoystickID(SDL_GetGamepadJoystick(gamepad));
                        if (gamepad_instance_id_is_known(joystick_instance_id)) {
                            return true;
                        }
                        SDL_SetGamepadPlayerIndex(gamepad, gamepad_slot);
                        open_game_controllers.emplace_back(
                            shared_ptr<SDL_Gamepad>(gamepad, SDL_CloseGamepad)
                        );
                    }
                }
                // ...but fall back on the good, old SDL_Joystick API.
                else if (SDL_Joystick* joystick = SDL_OpenJoystick(i)) {
                    gamepad_slot = available_gamepad_slot_index();
                    joystick_instance_id = SDL_GetJoystickID(joystick);
                    if (gamepad_instance_id_is_known(joystick_instance_id)) {
                        return true;
                    }
                    SDL_SetJoystickPlayerIndex(joystick, gamepad_slot);
                    open_joysticks.emplace_back(
                        shared_ptr<SDL_Joystick>(joystick, SDL_CloseJoystick)
                    );
                }

                // Reserve gamepad slot and issue gamepad connection event
                if (gamepad_slot >= 0 && joystick_instance_id >= 0) {
                    gamepad_slots[gamepad_slot] = joystick_instance_id;
                    enqueue_gamepad_connection_event(gamepad_slot, true, -1);
                }
                break;
            }
            case SDL_EVENT_JOYSTICK_REMOVED: {
                int gamepad_slot = gamepad_slot_index(e->jdevice.which);
                if (gamepad_slot >= 0) {
                    enqueue_gamepad_connection_event(gamepad_slot, false, e->jdevice.which);
                }
                break;
            }

            case SDL_EVENT_FINGER_DOWN:
            case SDL_EVENT_FINGER_UP:
            case SDL_EVENT_FINGER_CANCELED:
            case SDL_EVENT_FINGER_MOTION: {
                Touch touch;
                touch.id = e->tfinger.fingerID;
                touch.x = e->tfinger.x * window_width * mouse_scale_x + mouse_offset_x;
                touch.y = e->tfinger.y * window_height * mouse_scale_y + mouse_offset_y;
                touch.pressure = e->tfinger.pressure;

                size_t open_touch_index = 0;
                for (Touch &t : open_touches) {
                  if (t.id == touch.id) {
                    if (e->type == SDL_EVENT_FINGER_UP || e->type == SDL_EVENT_FINGER_CANCELED) {
                      open_touches.erase(open_touches.begin() + open_touch_index);
                    } else {
                      t.x = touch.x;
                      t.y = touch.y;
                      t.pressure = touch.pressure;
                    }

                    break;
                  }

                  open_touch_index++;
                }

                if (e->type == SDL_EVENT_FINGER_DOWN)
                  open_touches.emplace_back(touch);

                enqueue_touch_event(touch, e->type);
                break;
            }
        }
        return false;
    }

    double scale_axis(double value)
    {
        return value >= 0 ? value / SDL_JOYSTICK_AXIS_MAX : -value / SDL_JOYSTICK_AXIS_MIN;
    }

    // returns the gamepad slot index (0..NUM_GAMEPADS - 1) for the joystick instance id or -1 if not found
    int gamepad_slot_index(int joystick_instance_id) const
    {
        for (int i = 0; i < gamepad_slots.size(); i++) {
            if (gamepad_slots[i] == joystick_instance_id) {
                return i;
            }
        }

        return -1;
    }

    // returns first available gamepad slot or -1 if non are available
    int available_gamepad_slot_index() const
    {
        for (int i = 0; i < gamepad_slots.size(); i++) {
            if (gamepad_slots[i] == -1) {
                return i;
            }
        }

        return -1;
    }

    // returns whether the gamepad using the joystick instance id is known
    bool gamepad_instance_id_is_known(int id)
    {
        for (int j = 0; j < gamepad_slots.size(); j++) {
            if (gamepad_slots[j] == id) {
                return true;
            }
        }

        return false;
    }

    // frees the gamepad slot associated with this joystick instance id
    // and frees the SDL_GameController/SDL_Joystick
    void free_gamepad_slot(int instance_id)
    {
        int index = gamepad_slot_index(instance_id);

        for (int i = 0; i < open_game_controllers.size(); i++) {
            SDL_Joystick* joystick = SDL_GetGamepadJoystick(open_game_controllers[i].get());
            if (SDL_GetJoystickID(joystick) == instance_id) {
                open_game_controllers.erase(open_game_controllers.begin() + i);
                gamepad_slots[index] = -1;
                return;
            }
        }

        for (int i = 0; i < open_joysticks.size(); i++) {
            if (SDL_GetJoystickID(open_joysticks[i].get()) == instance_id) {
                open_joysticks.erase(open_joysticks.begin() + i);
                gamepad_slots[index] = -1;
                return;
            }
        }
    }

    struct GamepadBuffer
    {
        array<bool, NUM_BUTTONS_PER_GAMEPAD> buttons = { false };
        array<bool, 4> directions = { false };
        array<double, NUM_AXES_PER_GAMEPAD> axes = { 0.0 };
    };

    void poll_gamepads()
    {
        // This gamepad is an OR-ed version of all the other gamepads.
        // If button3 is pressed on any attached gamepad, down(GP_BUTTON_3) will return true.
        // This is handy for singleplayer games where you don't care which gamepad that player uses.
        GamepadBuffer any_gamepad;

        // Reset all axes values, they will be recalculated below.
        axis_states.fill(0.0);

        for (int i = 0; i < gamepad_slots.size(); ++i) {
            if (gamepad_slots[i] == -1) {
                continue;
            }

            // Poll data from SDL, using either of two API interfaces.
            GamepadBuffer current_gamepad;
            if (SDL_Gamepad* gamepad = SDL_GetGamepadFromID(gamepad_slots[i])) {
                current_gamepad = poll_game_controller(gamepad);
            }
            else {
                current_gamepad = poll_joystick(SDL_GetJoystickFromID(gamepad_slots[i]));
            }

            int axis_offset = NUM_AXES_PER_GAMEPAD * (i + 1);
            for (int a = 0; a < NUM_AXES_PER_GAMEPAD; ++a) {
                // Transfer the axes values into the global axis_state array..
                axis_states[a + axis_offset] = current_gamepad.axes[a];
                // Also transfer the gamepad-specific axes values into the "any gamepad" slots.
                // (Values with a higher amplitude override smaller ones.)
                if (abs(current_gamepad.axes[a]) > abs(axis_states[a])) {
                    axis_states[a] = current_gamepad.axes[a];
                }
            }

            // Now at the same time, enqueue all events for this particular
            // gamepad, and OR the keyboard state into any_gamepad.
            int offset = GP_RANGE_BEGIN + NUM_BUTTONS_PER_GAMEPAD * (i + 1);
            for (int j = 0; j < current_gamepad.buttons.size(); ++j) {
                any_gamepad.buttons[j] = any_gamepad.buttons[j] || current_gamepad.buttons[j];

                if (current_gamepad.buttons[j] && !button_states[j + offset]) {
                    button_states[j + offset] = true;
                    enqueue_event(j + offset, true);
                }
                else if (!current_gamepad.buttons[j] && button_states[j + offset]) {
                    button_states[j + offset] = false;
                    enqueue_event(j + offset, false);
                }
            }
            int direction_offset = GP_LEFT + 4 * (i + 1);
            for (int d = 0; d < 4; ++d) {
                any_gamepad.directions[d] = any_gamepad.directions[d] || current_gamepad.directions[d];

                if (current_gamepad.directions[d] && !button_states[d + direction_offset]) {
                    button_states[d + direction_offset] = true;
                    enqueue_event(d + direction_offset, true);
                }
                else if (!current_gamepad.directions[d] && button_states[d + direction_offset]) {
                    button_states[d + direction_offset] = false;
                    enqueue_event(d + direction_offset, false);
                }
            }
        }

        // And lastly, enqueue events for the virtual "any" gamepad.
        for (int j = 0; j < any_gamepad.buttons.size(); ++j) {
            if (any_gamepad.buttons[j] && !button_states[j + GP_RANGE_BEGIN]) {
                button_states[j + GP_RANGE_BEGIN] = true;
                enqueue_event(j + GP_RANGE_BEGIN, true);
            }
            else if (!any_gamepad.buttons[j] && button_states[j + GP_RANGE_BEGIN]) {
                button_states[j + GP_RANGE_BEGIN] = false;
                enqueue_event(j + GP_RANGE_BEGIN, false);
            }
        }
        for (int d = 0; d < 4; ++d) {
            if (any_gamepad.directions[d] && !button_states[d + GP_LEFT]) {
                button_states[d + GP_LEFT] = true;
                enqueue_event(d + GP_LEFT, true);
            }
            else if (!any_gamepad.directions[d] && button_states[d + GP_LEFT]) {
                button_states[d + GP_LEFT] = false;
                enqueue_event(d + GP_LEFT, false);
            }
        }
    }

    void dispatch_enqueued_events()
    {
        for (const InputEvent& event : event_queue) {
            switch (event.type) {
                case InputEvent::ButtonDown:
                    button_states[event.id] = true;
                    if (input.on_button_down) {
                        input.on_button_down(Button(event.id));
                    }
                    break;
                case InputEvent::ButtonUp:
                    button_states[event.id] = false;
                    if (input.on_button_up) {
                        input.on_button_up(Button(event.id));
                    }
                    break;
                case InputEvent::GamepadConnected:
                    if (input.on_gamepad_connected) {
                        input.on_gamepad_connected(event.id);
                    }
                    break;
                case InputEvent::GamepadDisconnected:
                    if (input.on_gamepad_disconnected) {
                        input.on_gamepad_disconnected(event.id);
                    }
                    free_gamepad_slot(event.gamepad_instance_id);
                    break;
                case InputEvent::TouchBegan:
                    if (input.on_touch_began) {
                        input.on_touch_began(event.touch);
                    }
                    break;
                case InputEvent::TouchMoved:
                    if (input.on_touch_moved) {
                        input.on_touch_moved(event.touch);
                    }
                    break;
                case InputEvent::TouchEnded:
                    if (input.on_touch_ended) {
                        input.on_touch_ended(event.touch);
                    }
                    break;
                case InputEvent::TouchCancelled:
                    if (input.on_touch_cancelled) {
                        input.on_touch_cancelled(event.touch);
                    }
                    break;
            }
        }
        event_queue.clear();
    }

private:
    // For button down event: Button name value (>= 0)
    // For button up event: ~Button name value (< 0)
    vector<InputEvent> event_queue;

    void enqueue_event(unsigned id, bool down)
    {
        InputEvent event;
        event.type = down ? InputEvent::ButtonDown : InputEvent::ButtonUp;
        event.id = id;
        event_queue.push_back(event);
    }

    void enqueue_gamepad_connection_event(int gamepad_index_id, bool connected, int instance_id)
    {
        InputEvent event;
        event.type = connected ? InputEvent::GamepadConnected : InputEvent::GamepadDisconnected;
        event.id = gamepad_index_id;
        event.gamepad_instance_id = instance_id;
        event_queue.push_back(event);
    }

    void enqueue_touch_event(Touch touch, uint32_t touch_type)
    {
        InputEvent event;
        switch (touch_type) {
            case SDL_EVENT_FINGER_DOWN:
                event.type = InputEvent::TouchBegan;
                event.touch = touch;
                break;
            case SDL_EVENT_FINGER_MOTION:
                event.type = InputEvent::TouchMoved;
                event.touch = touch;
                break;
            case SDL_EVENT_FINGER_UP:
                event.type = InputEvent::TouchEnded;
                event.touch = touch;
                break;
            case SDL_EVENT_FINGER_CANCELED:
                event.type = InputEvent::TouchCancelled;
                event.touch = touch;
                break;
        }

        event_queue.push_back(event);
    }

    GamepadBuffer poll_game_controller(SDL_Gamepad* controller)
    {
        GamepadBuffer gamepad;

        // Poll axes first.
        gamepad.axes[GP_LEFT_STICK_X_AXIS] =
            scale_axis(SDL_GetGamepadAxis(controller, SDL_GAMEPAD_AXIS_LEFTX));
        gamepad.axes[GP_LEFT_STICK_Y_AXIS] =
            scale_axis(SDL_GetGamepadAxis(controller, SDL_GAMEPAD_AXIS_LEFTY));
        gamepad.axes[GP_RIGHT_STICK_X_AXIS] =
            scale_axis(SDL_GetGamepadAxis(controller, SDL_GAMEPAD_AXIS_RIGHTX));
        gamepad.axes[GP_RIGHT_STICK_Y_AXIS] =
            scale_axis(SDL_GetGamepadAxis(controller, SDL_GAMEPAD_AXIS_RIGHTY));
        gamepad.axes[GP_LEFT_TRIGGER_AXIS] =
            scale_axis(SDL_GetGamepadAxis(controller, SDL_GAMEPAD_AXIS_LEFT_TRIGGER));
        gamepad.axes[GP_RIGHT_TRIGGER_AXIS] =
            scale_axis(SDL_GetGamepadAxis(controller, SDL_GAMEPAD_AXIS_RIGHT_TRIGGER));

        gamepad.buttons[GP_DPAD_LEFT - GP_RANGE_BEGIN] =
            SDL_GetGamepadButton(controller, SDL_GAMEPAD_BUTTON_DPAD_LEFT);
        gamepad.buttons[GP_DPAD_RIGHT - GP_RANGE_BEGIN] =
            SDL_GetGamepadButton(controller, SDL_GAMEPAD_BUTTON_DPAD_RIGHT);
        gamepad.buttons[GP_DPAD_UP - GP_RANGE_BEGIN] =
            SDL_GetGamepadButton(controller, SDL_GAMEPAD_BUTTON_DPAD_UP);
        gamepad.buttons[GP_DPAD_DOWN - GP_RANGE_BEGIN] =
            SDL_GetGamepadButton(controller, SDL_GAMEPAD_BUTTON_DPAD_DOWN);

        int button = 0;
        for (; button < SDL_GAMEPAD_BUTTON_DPAD_UP; ++button) {
            gamepad.buttons[GP_BUTTON_0 + button - GP_RANGE_BEGIN] =
                SDL_GetGamepadButton(controller, (SDL_GamepadButton) button);
        }
        // Represent the triggers as buttons in addition to them being axes.
        gamepad.buttons[GP_BUTTON_0 + button++ - GP_RANGE_BEGIN] =
            gamepad.axes[GP_LEFT_TRIGGER_AXIS] >= 0.5;
        gamepad.buttons[GP_BUTTON_0 + button++ - GP_RANGE_BEGIN] =
            gamepad.axes[GP_RIGHT_TRIGGER_AXIS] >= 0.5;

        merge_directions(gamepad);
        return gamepad;
    }

    GamepadBuffer poll_joystick(SDL_Joystick* joystick)
    {
        GamepadBuffer gamepad;

        // Just guess that the first four axes are equivalent to two analog sticks.
        int axes = SDL_GetNumJoystickAxes(joystick);
        if (axes > 0) {
            gamepad.axes[GP_LEFT_STICK_X_AXIS] =
                scale_axis(SDL_GetJoystickAxis(joystick, 0));
        }
        if (axes > 1) {
            gamepad.axes[GP_LEFT_STICK_Y_AXIS] =
                scale_axis(SDL_GetJoystickAxis(joystick, 1));
        }
        if (axes > 2) {
            gamepad.axes[GP_RIGHT_STICK_X_AXIS] =
                scale_axis(SDL_GetJoystickAxis(joystick, 2));
        }
        if (axes > 3) {
            gamepad.axes[GP_RIGHT_STICK_Y_AXIS] =
                scale_axis(SDL_GetJoystickAxis(joystick, 3));
        }

        // All hats are merged into the DPad.
        int hats = SDL_GetNumJoystickHats(joystick);
        for (int hat = 0; hat < hats; ++hat) {
            Uint8 value = SDL_GetJoystickHat(joystick, hat);
            if (value & SDL_HAT_LEFT)  gamepad.buttons[GP_DPAD_LEFT  - GP_RANGE_BEGIN] = true;
            if (value & SDL_HAT_RIGHT) gamepad.buttons[GP_DPAD_RIGHT - GP_RANGE_BEGIN] = true;
            if (value & SDL_HAT_UP)    gamepad.buttons[GP_DPAD_UP    - GP_RANGE_BEGIN] = true;
            if (value & SDL_HAT_DOWN)  gamepad.buttons[GP_DPAD_DOWN  - GP_RANGE_BEGIN] = true;
        }

        int buttons = min<int>(NUM_BUTTONS_PER_GAMEPAD - 4, SDL_GetNumJoystickButtons(joystick));
        for (int button = 0; button < buttons; ++button) {
            if (SDL_GetJoystickButton(joystick, button)) {
                gamepad.buttons[GP_BUTTON_0 + button - GP_RANGE_BEGIN] = true;
            }
        }

        merge_directions(gamepad);
        return gamepad;
    }

    void merge_directions(GamepadBuffer& gamepad)
    {
        gamepad.directions[0] =
            gamepad.buttons[GP_DPAD_LEFT - GP_RANGE_BEGIN] ||
            gamepad.axes[GP_LEFT_STICK_X_AXIS] <= -0.5 ||
            gamepad.axes[GP_RIGHT_STICK_X_AXIS] <= -0.5;
        gamepad.directions[1] =
            gamepad.buttons[GP_DPAD_RIGHT - GP_RANGE_BEGIN] ||
            gamepad.axes[GP_LEFT_STICK_X_AXIS] >= +0.5 ||
            gamepad.axes[GP_RIGHT_STICK_X_AXIS] >= +0.5;
        gamepad.directions[2] =
            gamepad.buttons[GP_DPAD_UP - GP_RANGE_BEGIN] ||
            gamepad.axes[GP_LEFT_STICK_Y_AXIS] <= -0.5 ||
            gamepad.axes[GP_RIGHT_STICK_Y_AXIS] <= -0.5;
        gamepad.directions[3] =
            gamepad.buttons[GP_DPAD_DOWN - GP_RANGE_BEGIN] ||
            gamepad.axes[GP_LEFT_STICK_Y_AXIS] >= +0.5 ||
            gamepad.axes[GP_RIGHT_STICK_Y_AXIS] >= +0.5;
    }
};

Gosu::Input::Input(void* window)
: pimpl(new Impl(*this, (SDL_Window*)window))
{
}

Gosu::Input::~Input()
{
}

bool Gosu::Input::feed_sdl_event(void* event)
{
    return (pimpl->text_input && pimpl->text_input->feed_sdl_event(event)) ||
        pimpl->feed_sdl_event(static_cast<SDL_Event*>(event));
}

string Gosu::Input::id_to_char(Button btn)
{
    require_sdl_video();

    if (btn > KB_RANGE_END) return "";

    // SDL_GetKeyName returns "Space" for this value, but we want the character value.
    if (btn == KB_SPACE) return " ";
    SDL_Keycode keycode = SDL_GetKeyFromScancode(static_cast<SDL_Scancode>(btn), SDL_KMOD_NONE, false);
    if (keycode == SDLK_UNKNOWN) return "";

    const char* name = SDL_GetKeyName(keycode);
    if (name == nullptr) return "";

    u32string codepoints = utf8_to_composed_utc4(name);

    // Filter out names that are more than one logical character.
    if (codepoints.length() != 1) return "";

    // Always return lower case to be consistent with previous versions of Gosu.
    codepoints[0] = utf8proc_tolower(codepoints[0]);
    // Convert back to UTF-8.
    utf8proc_uint8_t utf8_buffer[4];
    auto len = utf8proc_encode_char(codepoints[0], utf8_buffer);
    return string(reinterpret_cast<char*>(utf8_buffer), len);
}

Gosu::Button Gosu::Input::char_to_id(string ch)
{
    require_sdl_video();

    SDL_Keycode keycode = SDL_GetKeyFromName(ch.c_str());
    return keycode == SDLK_UNKNOWN ? NO_BUTTON : Button(SDL_GetScancodeFromKey(keycode, nullptr));
}

std::string Gosu::Input::button_name(Button btn)
{
    require_sdl_video();

    SDL_Keycode keycode = SDL_GetKeyFromScancode(static_cast<SDL_Scancode>(btn), SDL_KMOD_NONE, false);
    return SDL_GetKeyName(keycode);
}

std::string Gosu::Input::gamepad_name(int index)
{
    if (index < 0 || index > gamepad_slots.size() - 1) {
        return "";
    }

    int instance_id = gamepad_slots[index];

    if (instance_id == -1) {
        return "";
    }

    if (SDL_Gamepad* game_controller = SDL_GetGamepadFromID(instance_id)) {
        return SDL_GetGamepadName(game_controller);
    }
    else if (SDL_Joystick* joystick = SDL_GetJoystickFromID(instance_id)) {
        return SDL_GetJoystickName(joystick);
    }

    return "";
}

bool Gosu::Input::down(Gosu::Button btn)
{
    if (btn == NO_BUTTON || btn >= NUM_BUTTONS) return false;

    return button_states[btn];
}

double Gosu::Input::axis(Gosu::Button btn)
{
    unsigned axis_id = btn - static_cast<unsigned>(GP_LEFT_STICK_X_AXIS);

    if (axis_id >= axis_states.size()) {
        throw std::out_of_range("Invalid axis ID: " + std::to_string(btn));
    }

    return axis_states[axis_id];
}

double Gosu::Input::mouse_x() const
{
    return pimpl->mouse_x * pimpl->mouse_scale_x + pimpl->mouse_offset_x;
}

double Gosu::Input::mouse_y() const
{
    return pimpl->mouse_y * pimpl->mouse_scale_y + pimpl->mouse_offset_y;
}

void Gosu::Input::set_mouse_position(double x, double y)
{
    pimpl->set_mouse_position(x, y);
}

void Gosu::Input::set_mouse_factors(double scale_x, double scale_y,
    double black_bar_width, double black_bar_height)
{
    pimpl->mouse_scale_x = scale_x;
    pimpl->mouse_scale_y = scale_y;
    pimpl->mouse_offset_x = -black_bar_width;
    pimpl->mouse_offset_y = -black_bar_height;
}

const Gosu::Touches& Gosu::Input::current_touches()
{
    return open_touches;
}

double Gosu::Input::accelerometer_x() const
{
    return 0.0;
}

double Gosu::Input::accelerometer_y() const
{
    return 0.0;
}

double Gosu::Input::accelerometer_z() const
{
    return 0.0;
}

void Gosu::Input::update()
{
    pimpl->update_mouse_position();
    pimpl->poll_gamepads();
    pimpl->dispatch_enqueued_events();
}

Gosu::TextInput* Gosu::Input::text_input() const
{
    return pimpl->text_input;
}

void Gosu::Input::set_text_input(TextInput* text_input)
{
    if (pimpl->text_input && text_input == nullptr) {
        SDL_StopTextInput(pimpl->window);
    }
    else if (pimpl->text_input == nullptr && text_input) {
        SDL_StartTextInput(pimpl->window);
    }

    pimpl->text_input = text_input;
}

void Gosu::Input::set_window_size(int width, int height)
{
  pimpl->window_width = width;
  pimpl->window_height = height;
}

std::string Gosu::Input::clipboard()
{
    require_sdl_video();

    std::shared_ptr<char> clipboard{SDL_GetClipboardText(), SDL_free};
    return std::string{clipboard.get()};
}

void Gosu::Input::set_clipboard(const std::string& text)
{
    require_sdl_video();

    SDL_SetClipboardText(text.c_str());
}

#endif
