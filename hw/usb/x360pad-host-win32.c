/*
 * Xbox 360 controller emulation: host input from XInput on Windows (Xbox
 * 360, Xbox One/Series and other XInput controllers, wired or wireless).
 *
 * XInput is loaded at run time so that the Guide button can be read
 * through the undocumented XInputGetStateEx (ordinal 100); without it the
 * documented XInputGetState is used and Guide comes from the keyboard only.
 *
 * The USB device calls in here under the BQL, so no locking is needed.
 *
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
#include "qemu/osdep.h"
#include <xinput.h>
#include "x360pad.h"

#define GUIDE_BIT 0x0400        /* XInputGetStateEx only */
#define RESCAN_US (1000 * 1000)

/*
 * XInput's wButtons uses the same bit layout as the 360 pad's report.
 */
QEMU_BUILD_BUG_ON(XINPUT_GAMEPAD_DPAD_UP != X360PAD_DUP);
QEMU_BUILD_BUG_ON(XINPUT_GAMEPAD_DPAD_RIGHT != X360PAD_DRIGHT);
QEMU_BUILD_BUG_ON(XINPUT_GAMEPAD_START != X360PAD_START);
QEMU_BUILD_BUG_ON(XINPUT_GAMEPAD_LEFT_SHOULDER != X360PAD_LB);
QEMU_BUILD_BUG_ON(XINPUT_GAMEPAD_A != X360PAD_A);
QEMU_BUILD_BUG_ON(XINPUT_GAMEPAD_Y != X360PAD_Y);
QEMU_BUILD_BUG_ON(GUIDE_BIT != X360PAD_GUIDE);

typedef DWORD (WINAPI *GetStateFn)(DWORD, XINPUT_STATE *);
typedef DWORD (WINAPI *SetStateFn)(DWORD, XINPUT_VIBRATION *);

static GetStateFn get_state;
static SetStateFn set_state;
static int slot = -1;           /* connected controller, -1: none */
static int64_t next_scan;
static char pad_name[32];

void x360pad_host_init(void)
{
    static const char *const dlls[] = {
        "xinput1_4.dll", "xinput1_3.dll", "xinput9_1_0.dll",
    };
    static bool done;

    if (done) {
        return;
    }
    done = true;
    for (size_t i = 0; i < ARRAY_SIZE(dlls) && !get_state; i++) {
        HMODULE h = LoadLibraryA(dlls[i]);
        if (!h) {
            continue;
        }
        /* xinput9_1_0 has no ordinal 100 */
        get_state = (GetStateFn)(void *)GetProcAddress(h,
                                                       MAKEINTRESOURCEA(100));
        if (!get_state) {
            get_state = (GetStateFn)(void *)GetProcAddress(h, "XInputGetState");
        }
        set_state = (SetStateFn)(void *)GetProcAddress(h, "XInputSetState");
        if (!get_state) {
            FreeLibrary(h);
        }
    }
}

bool x360pad_host_poll(X360PadInput *in)
{
    XINPUT_STATE st;

    memset(in, 0, sizeof(*in));
    if (!get_state) {
        return false;
    }
    if (slot >= 0 && get_state(slot, &st) != ERROR_SUCCESS) {
        slot = -1;
    }
    /*
     * Querying an empty slot is slow (it can take milliseconds), so look
     * for a newly connected controller at most once a second.
     */
    if (slot < 0) {
        int64_t now = g_get_monotonic_time();
        if (now < next_scan) {
            return false;
        }
        next_scan = now + RESCAN_US;
        for (int i = 0; i < XUSER_MAX_COUNT; i++) {
            if (get_state(i, &st) == ERROR_SUCCESS) {
                slot = i;
                snprintf(pad_name, sizeof(pad_name), "XInput controller %d",
                         i + 1);
                break;
            }
        }
        if (slot < 0) {
            return false;
        }
    }
    in->buttons = st.Gamepad.wButtons;
    in->lt = st.Gamepad.bLeftTrigger;
    in->rt = st.Gamepad.bRightTrigger;
    /* XInput and the 360 pad both report +y = up */
    in->lx = st.Gamepad.sThumbLX;
    in->ly = st.Gamepad.sThumbLY;
    in->rx = st.Gamepad.sThumbRX;
    in->ry = st.Gamepad.sThumbRY;
    return true;
}

const char *x360pad_host_name(void)
{
    return pad_name;
}

void x360pad_host_rumble(uint8_t big, uint8_t small)
{
    XINPUT_VIBRATION v = {
        .wLeftMotorSpeed = big * 257,       /* 0..255 -> 0..65535 */
        .wRightMotorSpeed = small * 257,
    };

    if (set_state && slot >= 0) {
        set_state(slot, &v);
    }
}
