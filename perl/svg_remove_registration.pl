#!/usr/bin/perl
# ai_contract: ai_assisted
use strict;
use warnings;
use Getopt::Long;
use XML::LibXML;

my $registration_size;
my $tolerance = 0.01;

GetOptions(
	'registration-size=f' => \$registration_size,
	'tolerance=f'         => \$tolerance,
) or die usage();

die usage()
  unless @ARGV == 2 && defined $registration_size;

my ( $input, $output ) = @ARGV;

my $parser = XML::LibXML->new();
my $doc    = $parser->parse_file( $input );

my ( $svg ) = $doc->findnodes( '/*[local-name()="svg"]' );
die "Could not find SVG root\n" unless $svg;

my $viewbox = $svg->getAttribute( 'viewBox' );
my @vb      = split /\s+/, $viewbox;

die "SVG has no usable viewBox\n" unless @vb == 4;

my ( $min_x, $min_y, $svg_w, $svg_h ) = @vb;
my $max_x = $min_x + $svg_w;
my $max_y = $min_y + $svg_h;

my $removed = 0;

for my $path ( $svg->findnodes( './/*[local-name()="path"]' ) ) {
	my $d = $path->getAttribute( 'd' );

	# OpenSCAD emits multiple independent shapes as
	# multiple M...Z subpaths within a single path.
	my @subpaths = split_subpaths( $d );

	next unless @subpaths;

	my @kept;

	for my $subpath ( @subpaths ) {

		my ( $sx, $sy, $ex, $ey ) = path_bbox( $subpath );

		# Not something we can understand.
		if ( !defined $sx ) {
			push @kept, $subpath;
			next;
		}

		my $width  = $ex - $sx;
		my $height = $ey - $sy;

		my $correct_size = abs( $width - $registration_size ) <= $tolerance
		  && abs( $height - $registration_size ) <= $tolerance;

		my $left   = abs( $sx - $min_x ) <= $tolerance;
		my $right  = abs( $ex - $max_x ) <= $tolerance;
		my $top    = abs( $sy - $min_y ) <= $tolerance;
		my $bottom = abs( $ey - $max_y ) <= $tolerance;

		my $corner =
		     ( $left && $top )
		  || ( $right && $top )
		  || ( $left  && $bottom )
		  || ( $right && $bottom );

		if ( $correct_size && $corner ) {
			print "Removing registration mark: " . "bbox [$sx,$sy] - [$ex,$ey]\n";
			$removed++;
		} else {
			push @kept, $subpath;
		}
	}

	if ( @kept ) {
		$path->setAttribute( 'd', join( ' ', @kept ) );
	} else {
		$path->parentNode->removeChild( $path );
	}
}

$doc->toFile( $output, 1 );

print "Removed $removed registration mark(s)\n";
print "Wrote $output\n";

sub split_subpaths {
	my ( $d ) = @_;

	# Registration rectangles produced by SCAD are independent
	# subpaths beginning with M. Keep the M with each subpath.
	my @parts = ( $d =~ /(?=[Mm])[^Mm]*/g );

	# The expression above deliberately leaves the M in the
	# following chunk, so rebuild using a simpler scanner.
	@parts = ();

	while ( $d =~ /([Mm][^Mm]*)(?=[Mm]|\z)/g ) {
		push @parts, $1;
	}

	return @parts;
}

sub path_bbox {
	my ( $path ) = @_;

	my @numbers = ( $path =~ /[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?/g );

	return unless @numbers >= 2;

	# For our registration geometry OpenSCAD uses simple
	# M/L/H/V-style paths. Extract coordinate pairs from the
	# path. H and V are handled separately below.

	my ( $x, $y );
	my ( $minx, $miny, $maxx, $maxy );

	while (
		$path =~ /
        ([MmLlHhVvZz])
        ([^MmLlHhVvZz]*)
    /gx
	  )
	{

		my ( $cmd, $args ) = ( $1, $2 );

		my @n = ( $args =~ /[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?/g );

		if ( $cmd =~ /[MmLl]/ ) {
			while ( @n >= 2 ) {
				my ( $nx, $ny ) = ( shift @n, shift @n );

				if ( $cmd eq 'm' || $cmd eq 'l' ) {
					$x += $nx // 0;
					$y += $ny // 0;
				} else {
					$x = $nx;
					$y = $ny;
				}

				$minx = !defined( $minx ) || $x < $minx ? $x : $minx;
				$maxx = !defined( $maxx ) || $x > $maxx ? $x : $maxx;
				$miny = !defined( $miny ) || $y < $miny ? $y : $miny;
				$maxy = !defined( $maxy ) || $y > $maxy ? $y : $maxy;

				# Subsequent coordinate pairs in an M are implicit Ls.
				$cmd = ( $cmd eq 'M' ) ? 'L' : 'l';
			}
		} elsif ( $cmd =~ /[Hh]/ ) {
			for my $nx ( @n ) {
				$x = ( $cmd eq 'h' ) ? $x + $nx : $nx;

				$minx = !defined( $minx ) || $x < $minx ? $x : $minx;
				$maxx = !defined( $maxx ) || $x > $maxx ? $x : $maxx;
			}
		} elsif ( $cmd =~ /[Vv]/ ) {
			for my $ny ( @n ) {
				$y = ( $cmd eq 'v' ) ? $y + $ny : $ny;

				$miny = !defined( $miny ) || $y < $miny ? $y : $miny;
				$maxy = !defined( $maxy ) || $y > $maxy ? $y : $maxy;
			}
		}
	}

	return unless defined $minx;

	return ( $minx, $miny, $maxx, $maxy );
}

sub usage {
	return <<"USAGE";
Usage:
    $0 --registration-size SIZE [--tolerance N] input.svg output.svg

Example:
    $0 --registration-size 5 comrie_top.svg comrie_top_clean.svg

The registration mark is removed only when:
  - its bounding box is SIZE x SIZE
  - and that bounding box touches an extreme SVG corner
USAGE
}
