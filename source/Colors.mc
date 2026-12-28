import Toybox.Application;

// Shared palette. Every color exists twice: (:window) builds (Instinct 2 / 2X,
// 1-bit screens) draw white on black, because dim or dark colors turn black there.
(:glance)
module Colors {
    // Theme-dependent background (set by applyTheme; default = Navy)
    (:plain) var BG = 0x1A2332;       // Dark navy background
    (:window) const BG = 0x000000;

    // Fixed palette — reads acceptably on both Navy and Black backgrounds
    (:plain) const ACCENT = 0x3DDBA8; // Vibrant teal-green (caffeine / safe)
    (:window) const ACCENT = 0xFFFFFF;

    // Text hierarchy
    const TEXT_PRIMARY = 0xFFFFFF;   // Large numbers, active state
    (:plain) const TEXT_SECONDARY = 0xAAAAAA; // Labels, captions
    (:window) const TEXT_SECONDARY = 0xFFFFFF;
    (:plain) const TEXT_DIM = 0x555555;       // Hints, inactive
    (:window) const TEXT_DIM = 0xFFFFFF;

    // Alert states; (:window) builds show NarrowText.limitMark instead
    (:plain) const WARNING = 0xFFAA00;        // Amber — 80% of limit
    (:window) const WARNING = 0xFFFFFF;
    (:plain) const DANGER = 0xE74C3C;         // Red — over limit
    (:window) const DANGER = 0xFFFFFF;

    // Structural — theme-dependent (set by applyTheme)
    (:plain) var TRACK = 0x2A3548;            // Progress bar background
    (:window) const TRACK = 0x000000;
    (:plain) var AXIS = 0x3D4A60;             // Graph axes
    (:window) const AXIS = 0xFFFFFF;
    (:plain) const BEDTIME = 0x5B8BD6;        // Bedtime marker
    (:window) const BEDTIME = 0xFFFFFF;

    // Apply the user-selected background theme to the mutable color vars.
    // Reads the `theme` number property: 0 = Navy (default), 1 = Black.
    // Safe to call from both the glance and full-view processes; call before drawing.
    (:plain)
    function applyTheme() {
        var theme = Application.Properties.getValue("theme");
        if (theme == null) { theme = 0; }
        if (theme == 1) {
            // Black — better contrast on MIP displays, better battery on AMOLED
            BG = 0x000000;
            TRACK = 0x1C1C1C;
            AXIS = 0x333333;
        } else {
            // Navy (default)
            BG = 0x1A2332;
            TRACK = 0x2A3548;
            AXIS = 0x3D4A60;
        }
    }

    // A 1-bit screen has one theme.
    (:window)
    function applyTheme() {
    }
}
