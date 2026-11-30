"""Consolidate drafts and flag semantic overlap for editorial review."""
import json
import re
from collections import Counter
from difflib import SequenceMatcher
from pathlib import Path

ROOT = Path(__file__).parent
FILES = ['seed_questions.json', 'early_learning.json', 'primary_learning.json',
         'older_learning.json', 'primary_learning_2.json']

def normalize(text):
    return re.sub(r'[^a-z0-9 ]', '', text.casefold())

def main():
    records = []
    for name in FILES:
        records.extend(json.loads((ROOT / name).read_text(encoding='utf-8')))
    records.sort(key=lambda x: x['id'])
    candidates = []
    for i, a in enumerate(records):
        for b in records[i+1:]:
            if a['subject'] != b['subject']:
                continue
            similarity = SequenceMatcher(None, normalize(a['question']), normalize(b['question'])).ratio()
            if similarity >= .70:
                candidates.append({'ids':[a['id'],b['id']], 'similarity':round(similarity,3),
                                   'questions':[a['question'],b['question']]})
    audit = {'count':len(records), 'distribution':{
        age:dict(Counter(x['subject'] for x in records if x['age_group']==age))
        for age in ['3-5','6-7','8-9']}, 'similarity_candidates':candidates,
        'note':'Similarity is a review aid, not a guarantee of semantic uniqueness.'}
    out = ROOT / 'audit'
    out.mkdir(exist_ok=True)
    (out / 'draft_bank.json').write_text(json.dumps(records,ensure_ascii=False,indent=2),encoding='utf-8')
    (out / 'review.json').write_text(json.dumps(audit,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps(audit,ensure_ascii=True,indent=2))

if __name__ == '__main__':
    main()
