"""Representative instances of the 16 randomized HTML question templates."""
import json
from pathlib import Path

# Each tuple is age, subject, topic, prompt, options, correct index, hint.
rows = [
    ('3-5','Math','Counting','Count the stars: ★ ★ ★', ['2','3','4','5'],1,'Count each star one by one.'),
    ('3-5','Math','Comparing groups','Which group has more: 2 apples or 4 bananas?', ['2 apples','4 bananas'],1,'Look for the larger group.'),
    ('3-5','Logic','Patterns','What comes next: red circle, blue square, red circle, ...?', ['red circle','blue square','yellow circle','green square'],1,'Follow the two shapes as they repeat.'),
    ('3-5','Logic','Matching','Which one does not match?', ['apple','banana','turtle','mango'],2,'Three are fruits and one is an animal.'),
    ('6-7','Math','Addition','Add: 7 + 5 = ?', ['11','12','13','14'],1,'Count up 5 from 7.'),
    ('6-7','Math','Subtraction','Subtract: 13 − 6 = ?', ['5','6','7','8'],2,'Count back 6 from 13.'),
    ('6-7','Logic','Number patterns','What number comes next: 3, 6, 9, ...?', ['10','11','12','13'],2,'Add 3 each time.'),
    ('6-7','Math','Even and odd','Pick the even number.', ['7','11','14','19'],2,'Even numbers can be split into pairs.'),
    ('6-7','Math','Comparing numbers','Which number is greater: 12 or 17?', ['12','17'],1,'Find the bigger number of the two.'),
    ('8-9','Math','Addition','Solve: 36 + 28 = ?', ['54','62','64','66'],2,'Add tens first, then ones.'),
    ('8-9','Math','Subtraction','Solve: 73 − 26 = ?', ['43','47','49','53'],1,'Take 26 away from 73.'),
    ('8-9','Math','Multiplication','Multiply: 6 × 4 = ?', ['20','22','24','28'],2,'Think of 6 sets of 4.'),
    ('8-9','Math','Division','Divide: 35 ÷ 5 = ?', ['5','6','7','8'],2,'Which number times 5 makes 35?'),
    ('8-9','Logic','Number patterns','Complete the pattern: 3, 5, 10, 12, ...', ['14','17','22','24'],3,'Look at how the steps alternate.'),
    ('8-9','Math','Subtraction word problems','Rani had 23 crayons and gave 8 away. How many remain?', ['13','15','17','31'],1,'Subtract 8 from 23.'),
    ('8-9','Math','Missing numbers','Find the missing number: ? + 9 = 24', ['13','14','15','16'],2,'Subtract 9 from 24.'),
]

questions = [dict(id=i, age_group=age, subject=subject, topic=topic,
                  question=question, options=options, correct_index=index,
                  hint=hint, source='html_existing')
             for i, (age, subject, topic, question, options, index, hint)
             in enumerate(rows, 1)]
Path(__file__).with_name('seed_questions.json').write_text(
    json.dumps(questions, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
