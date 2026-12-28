#!/usr/bin/env bash
root=$PWD
one() { pkg=hhgym-$1; doc=$pkg-doc-$2; src=$root/_rec/rec-$pkg/$pkg; [[ -d $src ]] || src=$root/_rec/rec-$pkg
  w=$(mktemp -d); mkdir -p $w/out $w/run; cp -r $pkg/. $w/run/; [[ -d tests/replay/calls/$pkg/files ]] && cp -r tests/replay/calls/$pkg/files/. $w/run/
  texlua tests/replay/pack.lua "$src" $doc $w/c.calls $w/exp
  (cd $w/run && texlua $root/tests/replay/replay.lua $root $w/c.calls $w/out 2>/dev/null)
  tr -d ' \t' < $w/out/values.txt > $w/a; tr -d ' \t' < $w/exp > $w/b
  texlua - $w/a $w/b $doc > $root/tests/replay/tmp-$doc.txt <<'L'
local A,B={},{} for l in io.lines(arg[1]) do A[#A+1]=l end for l in io.lines(arg[2]) do B[#B+1]=l end
print(arg[3],#A,#B) local n=0
for i=1,math.max(#A,#B) do local a,b=A[i] or "",B[i] or "" if a~=b then n=n+1 if n<=40 then
 local k=1 while a:byte(k)==b:byte(k) do k=k+1 end
 print(i,a:sub(1,70)) print("  replay "..string.format("%q",a:sub(math.max(1,k-30),k+60))) print("  latex  "..string.format("%q",b:sub(math.max(1,k-30),k+60))) end end end print(n)
L
}
one astro en & one complex de & one numerics de & one relativity de & wait
