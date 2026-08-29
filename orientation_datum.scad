$orientation_datum_version	   = "v1.0.1";
default_orientation_datum_size = 2;
module plate_datum(
	y,
	offset,
	orientation_datum_size = default_orientation_datum_size) {
	fwd((y / 2) - (orientation_datum_size)) orientation_datum();
}

module orientation_datum(orientation_datum_size = default_orientation_datum_size) {
	right_triangle(
		[ orientation_datum_size, orientation_datum_size ],
		anchor = BACK + LEFT);
}
