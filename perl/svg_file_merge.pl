#!/usr/bin/perl
# ai_contract: ai_assisted
use strict;
use warnings;
use XML::LibXML;

die "Usage: $0 output.svg input1.svg [input2.svg ...]\n"
    unless @ARGV >= 2;

my $output = shift @ARGV;
my @inputs = @ARGV;

my $parser = XML::LibXML->new();

# First input becomes the base document.
my $base = $parser->parse_file(shift @inputs);
my ($base_svg) = $base->findnodes('/*[local-name()="svg"]');

die "Could not find SVG root in base file\n"
    unless $base_svg;

my $base_viewbox = $base_svg->getAttribute('viewBox');

for my $input (@inputs) {

    my $doc = $parser->parse_file($input);
    my ($svg) = $doc->findnodes('/*[local-name()="svg"]');

    die "Could not find SVG root in $input\n"
        unless $svg;

    # Make sure all files use the same coordinate frame.
    my $viewbox = $svg->getAttribute('viewBox');

    if ($viewbox ne $base_viewbox) {
        die "ERROR: SVG coordinate frames do not match:\n"
          . "  Base:  $base_viewbox\n"
          . "  Input: $input: $viewbox\n";
    }

    # Append drawable elements in their original order.
    for my $node (
        $svg->findnodes(
            './*[local-name()="path" or
                 local-name()="polygon" or
                 local-name()="polyline" or
                 local-name()="rect" or
                 local-name()="circle" or
                 local-name()="ellipse" or
                 local-name()="line"]'
        )
    ) {
        $base_svg->appendChild(
            $base->importNode($node, 1)
        );
    }
}

$base->toFile($output, 1);

print "Wrote $output\n";
