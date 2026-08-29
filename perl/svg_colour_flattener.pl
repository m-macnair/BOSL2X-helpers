#!/usr/bin/perl
# ai_contract: ai_assisted
use strict;
use warnings;
use XML::LibXML;

die "Usage: $0 input.svg colour output.svg\n"
  unless @ARGV == 3;

my ( $input, $colour, $output ) = @ARGV;

my $parser = XML::LibXML->new();
my $doc    = $parser->parse_file( $input );

# All SVG elements which can carry fill/stroke.
for my $node (
	$doc->findnodes(
		'//*[local-name()="path" or
            local-name()="polygon" or
            local-name()="polyline" or
            local-name()="rect" or
            local-name()="circle" or
            local-name()="ellipse" or
            local-name()="line"]'
	)
  )
{
	$node->setAttribute( 'fill',   $colour );
	$node->setAttribute( 'stroke', 'none' );
}

$doc->toFile( $output, 1 );

print "Wrote $output\n";
