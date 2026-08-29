#!/usr/bin/perl
# ai_contract: ai_assisted
use strict;
use warnings;
use File::Basename qw(dirname);
use File::Spec;
use File::Temp qw(tempdir);
use POSIX qw(strftime);

# ------------------------------------------------------------
# Configuration
# ------------------------------------------------------------

my $OPENSCAD = '/mnt/x2/SCAD/openscad.sh';

my $COLOUR_FLATTENER = './svg_colour_flattener.pl';
my $FILE_MERGER      = './svg_file_merge.pl';
my $REG_REMOVER      = './svg_remove_registration.pl';

# Registration marks used by the project.
my $REGISTRATION_SIZE   = 10;
my $REGISTRATION_TOLERANCE = 2;

# Colour mapping.
my %COLOURS = (
	red     => 'red',
	green   => 'green',
	blue    => 'blue',
	cyan    => 'cyan',
	magenta => 'magenta',
	yellow  => 'yellow',
);

# ------------------------------------------------------------
# Arguments
# ------------------------------------------------------------

die <<"USAGE" unless @ARGV == 3;

Usage:
    $0 project.scad project_name layer1,layer2,...

Example:
    $0 comrie_paint_box_v1.scad comrie_mk1_v1 red,green,blue

Layer names correspond directly to SCAD modules:
    red    -> red_layer()
    green  -> green_layer()
    blue   -> blue_layer()
    cyan   -> cyan_layer()
    magenta -> magenta_layer()
    yellow -> yellow_layer()

USAGE

my ( $scad_file, $project, $layer_list ) = @ARGV;

die "SCAD file not found: $scad_file\n"
  unless -f $scad_file;

my @layers = split /,\s*/, $layer_list;

die "No layers specified\n"
  unless @layers;

for my $layer ( @layers ) {
	die "Unknown layer '$layer'\n"
	  unless exists $COLOURS{$layer};
}

# ------------------------------------------------------------
# Paths
# ------------------------------------------------------------

my $scad_abs   = File::Spec->rel2abs( $scad_file );
my $output_dir = dirname( $scad_abs );

my $timestamp = strftime( '%Y%m%d-%H%M%S', localtime );

my $tempdir = tempdir(
	CLEANUP => 1,
	TMPDIR  => 1,
);

# ------------------------------------------------------------
# Helpers
# ------------------------------------------------------------

sub run_command {
	my ( @command ) = @_;

	print "\n> ", join( ' ', map { "'$_'" } @command ), "\n";

	system( @command );

	if ( $? == -1 ) {
		die "Failed to execute $command[0]: $!\n";
	}

	if ( $? & 127 ) {
		die "$command[0] died with signal " . ( $? & 127 ) . "\n";
	}

	my $exit = $? >> 8;

	die "$command[0] failed with exit code $exit\n"
	  if $exit != 0;
}

sub write_wrapper {
	my ( $wrapper, $scad, $module ) = @_;

	open my $fh, '>', $wrapper
	  or die "Cannot write $wrapper: $!\n";

	print $fh <<"SCAD";
use <$scad>;

${module}();
SCAD

	close $fh
	  or die "Cannot close $wrapper: $!\n";
}

# ------------------------------------------------------------
# Build individual layers
# ------------------------------------------------------------

my @coloured_files;

for my $layer ( @layers ) {

	my $module = "${layer}_layer";

	my $uncoloured = File::Spec->catfile( $output_dir, "${project}-${layer}-uncoloured-${timestamp}.svg" );

	my $coloured = File::Spec->catfile( $output_dir, "${project}-${layer}-${timestamp}.svg" );

	my $wrapper = File::Spec->catfile( $tempdir, "${layer}_layer.scad" );

	print "\n========================================\n";
	print "BUILDING $layer LAYER\n";
	print "========================================\n";

	write_wrapper( $wrapper, $scad_abs, $module );

	# OpenSCAD renders the requested module.
	run_command( $OPENSCAD, '-o', $uncoloured, $wrapper );

	die "OpenSCAD did not produce $uncoloured\n"
	  unless -f $uncoloured;

	# Flatten to a solid colour and remove strokes.
	run_command( $COLOUR_FLATTENER, $uncoloured, $COLOURS{$layer}, $coloured );

	die "Colour flattener did not produce $coloured\n"
	  unless -f $coloured;

	push @coloured_files, $coloured;
}

# ------------------------------------------------------------
# Merge layers
# ------------------------------------------------------------

my $merged = File::Spec->catfile( $output_dir, "${project}-candidate-${timestamp}.svg" );

print "\n========================================\n";
print "MERGING LAYERS\n";
print "========================================\n";

run_command( $FILE_MERGER, $merged, @coloured_files );

die "Merge did not produce $merged\n"
  unless -f $merged;

# ------------------------------------------------------------
# Remove registration marks
# ------------------------------------------------------------

my $final = File::Spec->catfile( $output_dir, "${project}-${timestamp}.svg" );

print "\n========================================\n";
print "REMOVING REGISTRATION MARKS\n";
print "========================================\n";

run_command( $REG_REMOVER, '--registration-size', $REGISTRATION_SIZE, '--tolerance', $REGISTRATION_TOLERANCE, $merged, $final );

die "Registration remover did not produce $final\n"
  unless -f $final;

# ------------------------------------------------------------
# Done
# ------------------------------------------------------------

print "\n========================================\n";
print "BUILD COMPLETE\n";
print "========================================\n";

print "Project: $project\n";
print "Layers:  ", join( ', ', @layers ), "\n";
print "Output:  $final\n";
