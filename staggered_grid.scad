/* module and functions to effectively design a staggered grid of arbitrary circles*/
$staggered_grid_version = "v1.0.0";
module staggered_grid(
	ranks,
	files,
	subject_D,
	plate_x,
	plate_y,
	circular_footprint_margin = 1.5) {
	circular_footprint = subject_D + circular_footprint_margin;
	grid_x			   = _get_staggered_grid_x(ranks, subject_D, circular_footprint);

	grid_y = _get_staggered_grid_y(files, subject_D, circular_footprint);

	grid_offset_x = (plate_x - grid_x) / 2;
	grid_offset_y = (plate_y - grid_y) / 2;

	for (f = [0:files - 1]) {
		row_ranks = (f % 2 == 0)
						? ranks
						: ranks - 1;

		row_x =
			subject_D + (row_ranks - 1) * circular_footprint;

		row_offset_x =
			(grid_x - row_x) / 2;

		for (r = [0:row_ranks - 1]) {
			translate([
				-plate_x / 2 + grid_offset_x + row_offset_x + subject_D / 2 + r * circular_footprint,

				-plate_y / 2 + grid_offset_y + subject_D / 2 + f * circular_footprint * sqrt(3) / 2
			])
				children();
		}
	}
}

function circles_fit(D, axis_dimension) = floor(axis_dimension / D);

function _get_staggered_grid_x(
	ranks,
	diameter,
	spacing) =
	diameter + ((ranks - 1) * spacing);

function _get_staggered_grid_y(
	files,
	diameter,
	spacing) =
	diameter + ((files - 1) * spacing * sqrt(3) / 2);