/*ABSTRACT: given a symbol table, calculate text width + helpers */
font_measurement_verson = "v1.0.0";
function string_width(glyph_table, font_size, string) =
	sum([for (i = [0:len(string) - 1])
			char_glyph_width(glyph_table, string[i])]) *
	font_size;

function char_glyph_width(glyph_table, char) =
	let(
		matches = [for (glyph = glyph_table) if (glyph[0] == char)
				glyph[1]])
		assert(len(matches) == 1, str("Glyph not found: ", char))
			matches[0];

/*Because Super Onigiri doesn't have lowercase - not 100% reliable*/
function char_to_upper(c) =
	let(n = ord(c))(n >= ord("a") && n <= ord("z"))
		? chr(n - 32)
		: c;

function string_to_upper(txt) =
	[for (i = [0:len(txt) - 1])
			char_to_upper(txt[i])];

function string_to_upper_string(txt, i = 0) =
	i >= len(txt)
		? ""
		: str(
			  char_to_upper(txt[i]),
			  string_to_upper_string(txt, i + 1));

/* get the scale factor required if a string is longer than arbitrary width*/
function conditional_text_scale_factor_on_axis(
	glyph_table, font_size, max_dimension, this_text) =
	let(width = string_width(glyph_table, font_size, this_text))
				width
			> max_dimension
		? max_dimension / width
		: 1;

module conditional_resize_text_on_axis(
	glyph_table, font_size, max_dimension, this_text) {
	width = string_width(glyph_table, font_size, this_text);

	if (width > max_dimension) {
		echo("resizing")
			resize([ max_dimension, 0, 0 ])
				children();
	} else {
		children();
	}
}

/*given a root and an overwrite glyph table, merge them so the second has priority */
function merge_glyph_tables(base, overrides) =
	concat(
		[for (glyph = base) if (!glyph_in_table(overrides, glyph[0]))
			glyph],
		overrides);

function glyph_in_table(table, char) =
	len([for (glyph = table) if (glyph[0] == char) glyph]) > 0;

/* I was optimistic thinking font handling was going to be easy */
function scaled_glyph_width_table(glyph_table, render_scale = 1) =
	[for (glyph = glyph_table)
			[glyph[0], glyph[1] * render_scale]];