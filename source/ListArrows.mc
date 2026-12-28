import Toybox.Graphics;

// Scroll arrows for the log and history lists: a small triangle centred on
// cx, cy, pointing up or down. Drawn only while rows are hidden that way.
module ListArrows {

    (:plain)
    function halfWidth(height) {
        var s = height * 2 / 100;
        return (s < 3) ? 3 : s;
    }

    // 3 px would be hard to see on a 1-bit screen.
    (:window)
    function halfWidth(height) {
        return 5;
    }

    function draw(dc, cx, cy, height, up) {
        var s = halfWidth(height);
        dc.setColor(Colors.TEXT_DIM, Graphics.COLOR_TRANSPARENT);
        if (up) {
            dc.fillPolygon([[cx - s, cy + s / 2], [cx + s, cy + s / 2], [cx, cy - s / 2]]);
        } else {
            dc.fillPolygon([[cx - s, cy - s / 2], [cx + s, cy - s / 2], [cx, cy + s / 2]]);
        }
    }
}
