#!/usr/bin/env bash
root=$PWD
one() { pkg=hhgym-$1; doc=$pkg-doc-$2; src=$root/_rec/rec-$pkg/$pkg; [[ -d $src ]] || src=$root/_rec/rec-$pkg
  w=$(mktemp -d); mkdir -p $w/out $w/run; cp -r $pkg/. $w/run/; [[ -d tests/replay/calls/$pkg/files ]] && cp -r tests/replay/calls/$pkg/files/. $w/run/
  texlua tests/replay/pack.lua "$src" $doc $w/c.calls $w/exp
  (cd $w/run && texlua $root/tests/replay/replay.lua $root $w/c.calls $w/out 2>/dev/null)
  tr -d ' \t' < $w/out/values.txt > $w/a; tr -d ' \t' < $w/exp > $w/b
  texlua .github/scripts/tmp-diff.lua $w/a $w/b $doc > $root/tests/replay/tmp-$doc.txt
}
one astro en & one complex de & one numerics de & one relativity de & wait
