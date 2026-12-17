import re,sys
import os
SRC=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','Sources','QSOStudio')+'/'
def block(text, start_pat):
    """Zwraca blok od linii pasującej do start_pat (regex) do odpowiadającej klamry, z poprzedzającymi komentarzami ///."""
    m=re.search(start_pat, text, re.M)
    assert m, start_pat
    i=text.index('{', m.start()); depth=0; j=i
    in_str=False
    while True:
        c=text[j]
        if c=='"' and text[j-1]!='\\': in_str=not in_str
        elif not in_str:
            if c=='{': depth+=1
            elif c=='}':
                depth-=1
                if depth==0: break
        j+=1
    # komentarze /// przed blokiem
    k=text.rfind('\n',0,m.start())
    return text[m.start():j+1]
def strip_imports(t): return re.sub(r'^import (CoreLocation|SwiftUI|AppKit|Network|AVFoundation|CoreAudio|PDFKit|Darwin)\s*$','',t,flags=re.M)
def main(dest):
  out={}
  geo=strip_imports(open(SRC+'Geo.swift').read())
  out['Geo.swift']=geo
  out['PathPrediction.swift']=strip_imports(open(SRC+'PathPrediction.swift').read())
  prop=open(SRC+'Propagation.swift').read()
  out['Greyline.swift']="import Foundation\nenum Greyline {\n"+block(prop,r'^\s*static func subsolarPoint')+"\n}\n"
  pota=open(SRC+'POTA.swift').read()
  spot=block(pota,r'^struct POTASpot')
  prog=block(pota,r'^\s*static func program\(of spot')
  refs=block(pota,r'^\s*static func parkRefs')
  out['POTASpot.swift']="import Foundation\n"+spot+"\nenum POTAManager {\n"+prog+"\n"+refs+"\n}\n"
  wb=open(SRC+'QO100WB.swift').read()
  sig=block(wb,r'^\s*struct Signal: Identifiable')
  det=block(wb,r'^\s*static func detect\(')
  asr=block(wb,r'^\s*static func alignedSymbolRate')
  consts="\n".join(l for l in wb.split('\n') if re.match(r'\s*nonisolated static let (spanLow|spanHigh|beacon)',l))
  out['WB.swift']="import Foundation\nenum QO100WBMonitor {\n"+consts+"\n"+sig+"\n"+det+"\n"+asr+"\n}\n"
  qo=open(SRC+'QO100.swift').read()
  dl=block(qo,r'^\s*static func downlink\(for spot: DXSpot\)')
  tr=[l for l in qo.split('\n') if 'static let translation' in l][0]
  out['QO100.swift']="import Foundation\nenum QO100Station {\n"+tr+"\n"+dl+"\n}\n"
  kst=open(SRC+'KSTChat.swift').read()
  parts=[block(kst,r'^\s*struct Message: Identifiable'),block(kst,r'^\s*struct User: Identifiable'),
         block(kst,r'^\s*nonisolated static func isPrompt'),block(kst,r'^\s*nonisolated static func parseChatLine'),
         block(kst,r'^\s*nonisolated static func parseUsers'),block(kst,r'^\s*nonisolated static func mentions'),
         block(kst,r'^\s*nonisolated static func captures')]
  out['KST.swift']="import Foundation\nenum KSTChat {\n"+"\n".join(parts)+"\n}\n"
  rot=open(SRC+'Rotator.swift').read()
  out['RotMath.swift']="import Foundation\nenum RotatorController {\n"+block(rot,r'^\s*nonisolated static func normalize')+"\n"+block(rot,r'^\s*nonisolated static func difference')+"\n}\n"
  for n,t in out.items():
      t=t.replace('nonisolated ','')
      open(os.path.join(dest,n),'w').write(t)
  print("ok", list(out))

if __name__=='__main__':
  import sys
  main(sys.argv[1] if len(sys.argv)>1 else '.')
