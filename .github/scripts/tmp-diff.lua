local A,B={},{} for l in io.lines(arg[1]) do A[#A+1]=l end for l in io.lines(arg[2]) do B[#B+1]=l end
print(arg[3],#A,#B) local n=0
for i=1,math.max(#A,#B) do local a,b=A[i] or "",B[i] or "" if a~=b then n=n+1 if n<=40 then
 local k=1 while a:byte(k)==b:byte(k) do k=k+1 end
 print(i,a:sub(1,70)) print("  replay "..string.format("%q",a:sub(math.max(1,k-30),k+60))) print("  latex  "..string.format("%q",b:sub(math.max(1,k-30),k+60))) end end end print(n)
