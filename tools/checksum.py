import sys
for f in sys.argv[1:]:
    b=open(f,'rb').read()
    h=0
    for i,c in enumerate(b):
        h=(h+c*((i%9973)+1))%2147483647
    print(f, len(b), h)
