"""Check rendered-text geometry across every PDF page."""
import json
from pathlib import Path
import pdfplumber

ROOT=Path(__file__).parent
path=ROOT.parent/'output'/'pdf'/'quiz_1500.pdf'
issues=[];count=0;pages=0
with pdfplumber.open(path) as doc:
    for i,page in enumerate(doc.pages,1):
        pages=i
        for ch in page.chars:
            count+=1
            if ch['x0']<0 or ch['x1']>page.width+.5 or ch['top']<0 or ch['bottom']>page.height+.5:
                issues.append({'page':i,'text':ch['text'],'bounds':[ch['x0'],ch['top'],ch['x1'],ch['bottom']]})
        page.close()
        if i%50==0:print('Checked page',i,flush=True)
report={'pages_checked':pages,'characters_checked':count,'off_page_characters':issues}
(ROOT/'audit'/'pdf_bounds.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
assert not issues,issues[:10]
print('All text lies within page bounds:',pages,'pages;',count,'characters',flush=True)
