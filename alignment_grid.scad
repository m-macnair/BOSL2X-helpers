/* arbitrary alignment grid to DWIM when exporting multiple layers of geometry*/
$staggered_grid_version = "v1.0.0";
module alignment_grid_corners(x, y, margin) {
	xcopies(x + margin, n = 2)
		ycopies(y + margin, n = 2)
			children();
}