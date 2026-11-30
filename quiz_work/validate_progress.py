"""Check saved records without representing an incomplete bank as finished."""
import collections
import json
from pathlib import Path

from build_bank import read_bank
root = Path(__file__).parent
questions = read_bank()

required = {'id', 'age_group', 'subject', 'topic', 'question', 'options',
            'correct_index', 'hint', 'source'}
ids, prompts = set(), set()
for item in questions:
    assert set(item) == required, item
    assert item['id'] not in ids, item['id']
    ids.add(item['id'])
    prompt = item['question'].strip().casefold()
    assert prompt and prompt not in prompts, item['question']
    prompts.add(prompt)
    options = item['options']
    assert 2 <= len(options) <= 4
    assert all(isinstance(option, str) and option.strip() for option in options)
    # Letter-case questions intentionally distinguish Pune, pune and pUne.
    assert len({option.strip() for option in options}) == len(options)
    assert isinstance(item['correct_index'], int) and 0 <= item['correct_index'] < len(options)
    assert item['hint'].strip()
    assert item['age_group'] in {'3-5', '6-7', '8-9'}
    assert item['subject'] in {'Math', 'Language/English', 'EVS/General Awareness', 'Logic'}
    assert item['source'] in {'html_existing', 'generated'}

print('Records:', len(questions))
print('By age:', dict(collections.Counter(q['age_group'] for q in questions)))
print('Exact structure and duplicate-text checks passed; answers and near-duplicates require review.')
