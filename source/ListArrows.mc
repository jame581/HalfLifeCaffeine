import Toybox.Graphics;

// Scroll arrows for the log and history lists: a small triangle centred on
// cx, cy, pointing up or down. Drawn only while rows are hidden that way.
module ListArrows {

    // Smallest half width in pixels; 3 would be hard to see on a 1-bit screen.
    (:plain) const MIN_SIZE = 3;
    (:window) const MIN_SIZE = 5;

    function draw(dc, cx, cy, height, up) {
        var s = height * 2 / 100;
        if (s < MIN_SIZE) { s = MIN_SIZE; }
        dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
        if (up) {
            dc.fillPolygon([[cx - s, cy + s / 2], [cx + s, cy + s / 2], [cx, cy - s / 2]]);
        } else {
            dc.fillPolygon([[cx - s, cy - s / 2], [cx + s, cy - s / 2], [cx, cy + s / 2]]);
        }
    }
}
