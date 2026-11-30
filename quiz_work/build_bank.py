"""Build durable 50-record batches from reviewed source drafts and compact authored rows.

Row format: topic | question | correct option | other options separated by ~ | hint
Metadata on first line: age_group | subject
"""
import json
import random
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).parent
BASE = ['seed_questions.json','early_learning.json','primary_learning.json',
        'older_learning.json','primary_learning_2.json']
TARGET = {'Math':200,'Language/English':120,'EVS/General Awareness':110,'Logic':70}

def read_bank():
    records=[]
    for name in BASE:
        records.extend(json.loads((ROOT/name).read_text(encoding='utf-8')))
    records.sort(key=lambda q:q['id'])
    fixes_path=ROOT/'editorial_fixes.json'
    if fixes_path.exists():
        fixes=json.loads(fixes_path.read_text(encoding='utf-8'))
        for q in records:
            q.update(fixes.get(str(q['id']),{}))
    for path in sorted((ROOT/'authored').glob('*.txt')):
        lines=path.read_text(encoding='utf-8').splitlines()
        age,subject=map(str.strip,lines[0].split('|'))
        for line_no,line in enumerate(lines[1:],2):
            if not line.strip() or line.startswith('#'): continue
            cells=[c.strip() for c in line.split('|')]
            if len(cells) not in (5,6): raise ValueError((path.name,line_no,cells))
            # Optional sixth column is a separately evaluated math check, not part of the export schema.
            topic,prompt,answer,others,hint=cells[:5]
            options=[answer]+[o.strip() for o in others.split('~')]
            records.append(dict(id=len(records)+1,age_group=age,subject=subject,
                                topic=topic,question=prompt,options=options,
                                correct_index=0,hint=hint,source='generated'))
    for q in records:
        answer=q['options'][q['correct_index']]
        random.Random(47000+q['id']).shuffle(q['options'])
        q['correct_index']=q['options'].index(answer)
    return records

def main():
    bank=read_bank()
    seen=set()
    keys={'id','age_group','subject','topic','question','options','correct_index','hint','source'}
    for i,q in enumerate(bank,1):
        assert set(q)==keys and q['id']==i,(i,q)
        assert q['age_group'] in ['3-5','6-7','8-9'] and q['subject'] in TARGET
        assert all(isinstance(q[k],str) and q[k].strip() for k in ['topic','question','hint'])
        assert 2<=len(q['options'])<=4 and len(set(q['options']))==len(q['options']),q
        assert 0<=q['correct_index']<len(q['options'])
        key=' '.join(q['question'].casefold().split())
        assert key not in seen,('Duplicate prompt',q)
        seen.add(key)
    counts={age:{s:sum(q['age_group']==age and q['subject']==s for q in bank) for s in TARGET} for age in ['3-5','6-7','8-9']}
    for age,subjects in counts.items():
        assert all(n<=TARGET[s] for s,n in subjects.items()),(age,subjects)
    dest=ROOT/'batches'
    dest.mkdir(exist_ok=True)
    for start in range(0,len(bank),50):
        end=min(start+50,len(bank))
        name=f'batch_{start//50+1:02d}.json'
        (dest/name).write_text(json.dumps(bank[start:end],ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    (ROOT/'audit'/'current_bank.json').write_text(json.dumps(bank,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({'total':len(bank),'counts':counts,'remaining':{a:{s:TARGET[s]-n for s,n in d.items()} for a,d in counts.items()}},indent=2))

if __name__=='__main__':main()
