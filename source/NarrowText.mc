import Toybox.Lang;

// Text for the space beside the round window of Instinct 2 / 2X, and what those
// 1-bit screens show in place of a warning color.
(:window, :glance)
module NarrowText {

    // Added after a day's intake: same thresholds as Util.intakeColor.
    function limitMark(intake, limit) {
        if (intake >= limit) { return " !!"; }
        if (intake >= (limit * 0.8).toNumber()) { return " !"; }
        return "";
    }

    // The text as one line, or as two broken at the last space that lets the
    // first fit maxFirst pixels. What still does not fit is cut with "…".
    // widthOf is a Method from String to pixels.
    function wrap(text, maxFirst, maxSecond, widthOf) {
        if (widthOf.invoke(text) <= maxFirst) { return [text]; }
        var at = -1;
        for (var i = 1; i < text.length() - 1; i++) {
            if (!text.substring(i, i + 1).equals(" ")) { continue; }
            if (widthOf.invoke(text.substring(0, i)) > maxFirst) { break; }
            at = i;
        }
        if (at < 0) { return [cut(text, maxFirst, widthOf)]; }
        return [text.substring(0, at),
            cut(text.substring(at + 1, text.length()), maxSecond, widthOf)];
    }

    function wrapOn(dc, font, text, maxFirst, maxSecond) {
        return wrap(text, maxFirst, maxSecond, new TextWidth(dc, font).method(:of));
    }

    function cut(text, max, widthOf) {
        if (widthOf.invoke(text) <= max) { return text; }
        for (var n = text.length() - 1; n > 0; n--) {
            var shorter = text.substring(0, n) + "…";
            if (widthOf.invoke(shorter) <= max) { return shorter; }
        }
        return "…";
    }
}

// Text widths as the Method NarrowText.wrap asks for.
(:window, :glance)
class TextWidth {
    private var _dc;
    private var _font;

    function initialize(dc, font) {
        _dc = dc;
        _font = font;
    }

    function of(text) {
        return _dc.getTextWidthInPixels(text, _font);
    }
}
