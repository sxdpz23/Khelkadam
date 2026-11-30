"""Verify final JSON and every question/choice/answer/clue in the exported PDF."""
import hashlib
import json
import re
from collections import Counter
from pathlib import Path
from pypdf import PdfReader
from build_bank import ROOT,TARGET

def norm(text):
    return ''.join(text.replace('\u2011','-').replace('\u2013','-').replace('\u2014','-').split())

def main():
    out=ROOT.parent/'output'
    bank=json.loads((out/'quiz_1500.json').read_text(encoding='utf-8'))
    expected={'id','age_group','subject','topic','question','options','correct_index','hint','source'}
    assert len(bank)==1500
    assert [q['id'] for q in bank]==list(range(1,1501))
    assert len({norm(q['question']).casefold() for q in bank})==1500
    for q in bank:
        assert set(q)==expected
        assert all(isinstance(q[k],str) and q[k].strip() for k in ['age_group','subject','topic','question','hint','source'])
        assert 2<=len(q['options'])<=4
        assert all(isinstance(o,str) and o.strip() for o in q['options'])
        assert len({o.strip() for o in q['options']})==len(q['options'])
        assert type(q['correct_index']) is int and 0<=q['correct_index']<len(q['options'])
        assert q['source'] in ['html_existing','generated']
    for age in ['3-5','6-7','8-9']:
        assert Counter(q['subject'] for q in bank if q['age_group']==age)==Counter(TARGET)
    assert Counter(q['source'] for q in bank)=={'html_existing':16,'generated':1484}
    batchpaths=sorted((ROOT/'final_batches').glob('batch_*.json'))
    assert len(batchpaths)==30
    batchrecords=[]
    for path in batchpaths:
        rows=json.loads(path.read_text(encoding='utf-8'))
        assert len(rows)==50
        batchrecords.extend(rows)
    assert batchrecords==bank
    for i,age in enumerate(['3-5','6-7','8-9']):assert all(q['age_group']==age for q in bank[500*i:500*(i+1)])
    reader=PdfReader(out/'pdf'/'quiz_1500.pdf')
    texts=[p.extract_text() for p in reader.pages]
    alltext='\n'.join(texts)
    matches=list(re.finditer(r'Q(\d{4})\s*\|',alltext))
    assert [int(m[1]) for m in matches]==list(range(1,1501)),len(matches)
    for i,(q,m) in enumerate(zip(bank,matches)):
        block=alltext[m.start():matches[i+1].start() if i<1499 else len(alltext)]
        compact=norm(block)
        assert norm(q['question']) in compact,('question missing',q['id'])
        for j,option in enumerate(q['options']):
            assert norm(f'{chr(65+j)}. {option}') in compact,('option missing',q['id'],j)
        ci=q['correct_index']
        assert norm(f"Answer {chr(65+ci)}: {q['options'][ci]}") in compact,('answer missing',q['id'])
        assert norm('Clue: '+q['hint']) in compact,('clue missing',q['id'])
        assert norm(q['subject']) in compact and norm(q['topic']) in compact
    # KeepTogether must put an entire question on one page, with its answer and hint.
    locations={}
    for page_no,text in enumerate(texts,1):
        for m in re.finditer(r'Q(\d{4})\s*\|',text):
            q=bank[int(m[1])-1]
            assert norm(q['hint']) in norm(text),('split question',q['id'],page_no)
            locations[q['id']]=page_no
    report={'records':1500,'by_age':{a:500 for a in ['3-5','6-7','8-9']},'per_age_subjects':TARGET,
      'exact_duplicate_prompts':0,'all_schema_checks':'pass','all_pdf_content_checks':'pass','thirty_batches_of_fifty':'pass',
      'question_blocks_kept_on_one_page':'pass','pdf_pages':len(reader.pages),
      'option_counts':dict(Counter(len(q['options']) for q in bank)),
      'answer_positions':dict(Counter(q['correct_index'] for q in bank)),
      'source_counts':dict(Counter(q['source'] for q in bank)),
      'age_start_pages':{a:locations[i*500+1] for i,a in enumerate(['3-5','6-7','8-9'])},
      'json_sha256':hashlib.sha256((out/'quiz_1500.json').read_bytes()).hexdigest(),
      'pdf_sha256':hashlib.sha256((out/'pdf'/'quiz_1500.pdf').read_bytes()).hexdigest(),
      'note':'Structural and text-presence checks complement, not replace, editorial and visual review.'}
    (ROOT/'audit'/'export_validation.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
    (ROOT/'audit'/'question_pages.json').write_text(json.dumps(locations,indent=2),encoding='utf-8')
    print(json.dumps(report,indent=2))

if __name__=='__main__':main()
