"""Flag likely rewordings; similarity alone is not an editorial decision."""
import json
import re
from difflib import SequenceMatcher
from build_bank import ROOT,read_bank

STOP=set('a an the what which is are of in to for and or with does do how many it its has have one two three four five six seven eight nine ten'.split())

def words(s):
    return set(re.findall(r'[a-z]+|\d+',s.casefold()))-STOP

def main():
    bank=read_bank(); pairs=[]
    ws=[words(q['question']) for q in bank]
    for i,a in enumerate(bank):
        for j in range(i+1,len(bank)):
            b=bank[j]
            if a['subject']!=b['subject']:continue
            union=ws[i]|ws[j]
            if not union:continue
            jac=len(ws[i]&ws[j])/len(union)
            if jac<.5:continue
            seq=SequenceMatcher(None,a['question'].casefold(),b['question'].casefold()).ratio()
            ansa=a['options'][a['correct_index']];ansb=b['options'][b['correct_index']]
            if seq<.75 and jac<.75:continue
            pairs.append({'ids':[a['id'],b['id']],'score':round((jac+seq)/2,3),
                          'questions':[a['question'],b['question']], 'answers':[ansa,ansb],
                          'ages':[a['age_group'],b['age_group']]})
    pairs.sort(key=lambda x:x['score'],reverse=True)
    (ROOT/'audit'/'overlap_candidates.json').write_text(json.dumps(pairs,ensure_ascii=False,indent=2),encoding='utf-8')
    print('Candidates',len(pairs))
    for p in pairs:print(json.dumps(p,ensure_ascii=True))

if __name__=='__main__':main()
