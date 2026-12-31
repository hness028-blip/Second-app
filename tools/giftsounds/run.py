import sys;sys.path.insert(0,'/tmp/g')
import importlib,own
for m in sys.argv[1].split(','):importlib.import_module(m)
L=sys.argv[2:] or list(own.D)
if __name__=='__main__':
    with own.Pool(4) as p:
        for n in p.imap_unordered(own.go,L):print(n,end=' ',flush=True)
