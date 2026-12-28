import Toybox.Test;
import Toybox.Lang;

// Layout of the 1-bit watches with a round window (Instinct 2 / 2X).
// (:window) keeps these tests out of every other watch's test build.

(:test, :window)
function testWindowPaletteIsBlackAndWhite(logger) {
    Colors.applyTheme();
    return Colors.BG == 0x000000 && Colors.TRACK == 0x000000
        && Colors.TEXT_DIM == 0xFFFFFF && Colors.TEXT_SECONDARY == 0xFFFFFF
        && Colors.ACCENT == 0xFFFFFF && Colors.WARNING == 0xFFFFFF
        && Colors.DANGER == 0xFFFFFF && Colors.AXIS == 0xFFFFFF;
}
