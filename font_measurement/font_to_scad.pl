#!/usr/bin/perl
# ai_contract: ai_assisted
# DRAFT
use strict;
use warnings;
use Getopt::Long qw(GetOptions);

# Generate an OpenSCAD glyph advance-width table from a TrueType/OpenType font.
#
# Requires:
#   Font::TTF
#
# Usage:
#   font_to_scad.pl FONT.ttf
#   font_to_scad.pl --name my_font_glyph_table FONT.ttf
#   font_to_scad.pl --name my_font_glyph_table FONT.ttf > my_font.scad
#
# Widths are emitted as normalised em units:
#   advance_width / unitsPerEm
#
# The table contains one entry for each Unicode code point in the font's
# best available cmap. Entries are emitted as:
#   [chr(CODEPOINT), WIDTH] // U+XXXX glyph_name

my $name;
my $help = 0;

GetOptions(
	'name=s' => \$name,
	'help|h' => \$help,
) or die usage();

if ( $help ) {
	print usage();
	exit 0;
}

my $font_file = shift @ARGV
  or die usage();

die "Unexpected extra arguments: @ARGV\n" if @ARGV;

eval {
	require Font::TTF::Font;
	1;
} or die <<"ERR";
Font::TTF is required but could not be loaded.

Install it with your system Perl package manager or CPAN, for example:
    cpan Font::TTF

ERR

$name //= derive_name( $font_file );

# Keep the generated SCAD identifier valid and predictable.
$name =~ s/[^A-Za-z0-9_]/_/g;
$name = "glyph_table" unless $name =~ /^[A-Za-z_]/;

my $font = Font::TTF::Font->new( -file => $font_file, )
  or die "Could not open font '$font_file'\n";

$font->read;
$font->tables_do(
	sub {
		my ( $tag, $table ) = @_;

		# Font::TTF lazily loads tables; nothing else required here.
	}
);

my $head = $font->{'head'}
  or die "Font has no 'head' table\n";

$head->read;

my $units_per_em = $head->{'unitsPerEm'}
  or die "Could not determine unitsPerEm\n";

# Read horizontal metrics.
my $hhea = $font->{'hhea'}
  or die "Font has no 'hhea' table\n";
$hhea->read;

my $hmtx = $font->{'hmtx'}
  or die "Font has no 'hmtx' table\n";
$hmtx->read;

# Build Unicode -> glyph-name map from the best cmap subtable.
my $cmap = $font->{'cmap'}
  or die "Font has no 'cmap' table\n";
$cmap->read;

my %unicode_to_glyph;

# Prefer a Unicode cmap. Font::TTF stores subtables in 'Tables'.
# Select the most useful Unicode-capable table, preferring format 12
# (full Unicode) and then format 4.
my @cmaps = @{$cmap->{'Tables'} || []};

my @unicode_cmaps = grep { defined( $_->{'Platform'} ) && ( $_->{'Platform'} == 0 || ( $_->{'Platform'} == 3 && defined( $_->{'Encoding'} ) && ( $_->{'Encoding'} == 1 || $_->{'Encoding'} == 10 ) ) ) } @cmaps;

die "No Unicode cmap found in '$font_file'\n" unless @unicode_cmaps;

@unicode_cmaps = sort { cmap_priority( $a ) <=> cmap_priority( $b ) } @unicode_cmaps;

my $best_cmap = $unicode_cmaps[0];
$best_cmap->read;

my $map = $best_cmap->{'val'};
die "Unicode cmap contains no mappings\n" unless $map && ref( $map ) eq 'HASH';

for my $cp ( keys %$map ) {
	my $glyph = $map->{$cp};
	next unless defined $glyph;
	next unless $cp =~ /^\d+$/;
	$unicode_to_glyph{0 + $cp} = $glyph;
}

# Output sorted by Unicode code point.
print "// Generated from: $font_file\n";
print "// unitsPerEm: $units_per_em\n";
print "// Widths are normalised advance widths (advance / unitsPerEm).\n";
print "//\n";
print "// Do not edit generated values by hand; regenerate from the font.\n";
print "//\n";
print "function ${name}() = [\n";

my @codepoints = sort { $a <=> $b } keys %unicode_to_glyph;

for my $idx ( 0 .. $#codepoints ) {
	my $cp         = $codepoints[$idx];
	my $glyph_name = $unicode_to_glyph{$cp};

	my $advance = advance_width( $hmtx, $glyph_name, $units_per_em );
	my $width   = $advance / $units_per_em;

	# Six decimal places matches the precision used in our existing tables
	# while keeping the generated SCAD reasonably compact.
	my $width_str = sprintf( "%.6f", $width );

	my $unicode      = sprintf( "%04X", $cp );
	my $comment_name = defined( $glyph_name ) ? $glyph_name : '?';

	my $comma = ( $idx < $#codepoints ) ? ',' : '';

	print sprintf( "    [chr(%d), %s]%s // U+%s %s\n", $cp, $width_str, $comma, $unicode, $comment_name );
}

print "];\n";

$font->release if $font->can( 'release' );

exit 0;

sub advance_width {
	my ( $hmtx, $glyph_name, $units_per_em ) = @_;

	# Font::TTF::Hmtx exposes metrics as:
	#   metrics => { glyph_name => [advanceWidth, lsb] }
	my $metrics = $hmtx->{'metrics'}
	  or die "No horizontal metrics found\n";

	if ( exists $metrics->{$glyph_name} ) {
		return $metrics->{$glyph_name}[0];
	}

	# Defensive fallback for malformed/unusual fonts.
	die "No horizontal advance width for glyph '$glyph_name'\n";
}

sub cmap_priority {
	my ( $cmap ) = @_;

	my $platform = $cmap->{'Platform'} // -1;
	my $encoding = $cmap->{'Encoding'} // -1;
	my $format   = $cmap->{'Format'}   // 0;

	# Prefer Windows Unicode full repertoire (format 12), then
	# Windows BMP (format 4), then platform 0 Unicode.
	return 0 if $platform == 3 && $encoding == 10 && $format == 12;
	return 1 if $platform == 3 && $encoding == 10;
	return 2 if $platform == 3 && $encoding == 1 && $format == 4;
	return 3 if $platform == 3 && $encoding == 1;
	return 4 if $platform == 0 && $format == 12;
	return 5 if $platform == 0;
	return 9;
}

sub derive_name {
	my ( $file ) = @_;

	$file =~ s{\\}{/}g;
	$file =~ s{.*/}{};
	$file =~ s/\.(?:ttf|otf|ttc|otc)$//i;

	$file =~ s/[^A-Za-z0-9]+/_/g;
	$file =~ s/^_+//;
	$file =~ s/_+$//;

	return lc( $file ) . "_glyph_table";
}

sub usage {
	return <<"USAGE";
Usage:
    $0 [--name FUNCTION_NAME] FONT_FILE

Generate an OpenSCAD glyph advance-width table from a TTF/OTF font.

Options:
    --name NAME     Name of the generated SCAD function.
                    Default: derived from the font filename.

    -h, --help      Show this help.

Examples:
    $0 DejaVuSans.ttf
    $0 --name super_onigiri_glyph_table SuperOnigiri.ttf
    $0 DejaVuSans.ttf > dejavu_sans_glyph_table.scad

The generated widths are normalised to em units, so they can be
multiplied by the OpenSCAD text() size.

Requires the Perl Font::TTF module.

USAGE
}
