import sys, os
sys.path.insert(0, os.path.expanduser("~/act4-xs/wave-evidence/scripts"))
from wavelib import *
tag=sys.argv[1]; path=sys.argv[2]; B=int(sys.argv[3]); specs=sys.argv[4:]
ctx=WaveCtx(path,B)
print("TAG",tag)
for spec in specs:
    # spec name@cycle
    n,c=spec.rsplit('@',1); c=int(c)
    try:
        print(n,"@",c,"=",hex(ctx.at(n,c)))
    except Exception as e: print("ERR",n,e)
ctx.close()
