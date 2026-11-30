"""Additional short, self-contained questions for the youngest age group."""
import json
from pathlib import Path

rows = [
 ('Math','Counting','How many wheels does a bicycle have?',['1','2','3','4'],1,'Look at the front and back.'),
 ('Math','Counting','How many sides does a triangle have?',['2','3','4','5'],1,'Count its straight sides.'),
 ('Math','Shapes','Which shape is round like a ball?',['circle','square','triangle','rectangle'],0,'It has no corners.'),
 ('Math','Shapes','Which shape has four equal sides?',['triangle','square','circle','oval'],1,'Count the sides and look at their lengths.'),
 ('Math','Numbers','Which number comes after 4?',['3','5','6','2'],1,'Count up from 1.'),
 ('Math','Numbers','Which number comes before 7?',['5','6','8','9'],1,'Say the numbers in order.'),
 ('Math','Comparing quantities','Which is fewer: 1 cup or 3 cups?',['1 cup','3 cups'],0,'Look for the smaller group.'),
 ('Math','Position','A toy is under a table. Where is it?',['above the table','under the table','on the table','inside a cup'],1,'Listen for the place word.'),
 ('Math','Size','Which is usually bigger?',['an elephant','an ant'],0,'Think of the animal with a trunk.'),
 ('Math','Counting','How many fingers are on one hand?',['3','4','5','6'],2,'Count each finger and your thumb.'),
 ('Language/English','Letters','Which letter starts the word cat?',['C','B','D','M'],0,'Listen to the first sound in cat.'),
 ('Language/English','Letters','Which letter starts the word sun?',['T','S','P','L'],1,'Listen to the first sound in sun.'),
 ('Language/English','Letters','Which is the small letter for A?',['b','d','a','e'],2,'Find the matching little letter.'),
 ('Language/English','Letters','Which letter comes after B?',['A','C','D','E'],1,'Say A, B, and the next letter.'),
 ('Language/English','Rhyming words','Which word rhymes with hat?',['sun','cat','dog','pig'],1,'Listen for the same ending sound.'),
 ('Language/English','Rhyming words','Which word rhymes with tree?',['bee','cup','hat','fox'],0,'Listen for the long ee sound.'),
 ('Language/English','Vocabulary','What do we use to read a story?',['book','shoe','spoon','ball'],0,'It has pages.'),
 ('Language/English','Opposites','What is the opposite of hot?',['cold','big','fast','wet'],0,'Think of ice.'),
 ('Language/English','Opposites','What is the opposite of up?',['in','down','near','open'],1,'Think of where a falling leaf goes.'),
 ('Language/English','Everyday words','What do you say when someone helps you?',['Thank you','Good night','Goodbye','Sorry'],0,'Use kind words to show you are glad.'),
 ('EVS/General Awareness','Animals','Which animal says meow?',['cat','cow','duck','dog'],0,'It is a small animal that may purr.'),
 ('EVS/General Awareness','Animals','Which animal has a long trunk?',['elephant','goat','rabbit','hen'],0,'It is a very large animal.'),
 ('EVS/General Awareness','Body parts','What do you use to hear a song?',['ears','eyes','hands','feet'],0,'They are on the sides of your head.'),
 ('EVS/General Awareness','Body parts','What do you use to smell a flower?',['nose','knee','elbow','toe'],0,'It is on your face.'),
 ('EVS/General Awareness','Plants','What do plants need to drink?',['water','sand','paper','soap'],0,'It comes from the tap.'),
 ('EVS/General Awareness','Food','Which food is a fruit?',['banana','rice','bread','egg'],0,'It has a yellow peel when ripe.'),
 ('EVS/General Awareness','Hygiene','What should you use to wash your hands?',['soap and water','paint','sand','glue'],0,'They help clean away dirt.'),
 ('EVS/General Awareness','Weather','What can keep you dry in rain?',['umbrella','pillow','plate','comb'],0,'You can hold it above your head.'),
 ('EVS/General Awareness','Transport','Which travels on water?',['boat','bus','bicycle','train'],0,'It can float.'),
 ('EVS/General Awareness','Daily routines','When do we usually see stars?',['at night','at lunchtime','in the morning','at noon'],0,'Look at the dark sky.'),
 ('Logic','Sorting','Which one is a vegetable?',['carrot','shoe','ball','cup'],0,'It grows in the ground and can be eaten.'),
 ('Logic','Patterns','What comes next: clap, tap, clap, tap, ...?',['clap','jump','sleep','wave'],0,'The two actions repeat.'),
 ('Logic','Matching','Which two things go together?',['shoe and foot','shoe and spoon','shoe and leaf','shoe and cloud'],0,'Think about where you wear a shoe.'),
 ('Logic','Sequences','You will wear socks under your shoes. What do you put on first?',['socks','shoes'],0,'One goes inside the other.'),
 ('Logic','Classification','Which one can fly?',['butterfly','fish','snail','earthworm'],0,'It has colourful wings.'),
 ('Logic','Everyday reasoning','The floor is wet. What should you do?',['walk carefully','run fast','jump on it','slide on it'],0,'Think about how to avoid slipping.'),
 ('Logic','Size order','Which is usually the smallest?',['a marble','a chair','a door','a bus'],0,'Which can fit in your hand?'),
 ('Logic','Sorting','Which one is different?',['spoon','fork','plate','sock'],3,'Three belong at a meal.'),
]

questions = [dict(id=i, age_group='3-5', subject=subject, topic=topic, question=question,
                  options=options, correct_index=index, hint=hint, source='generated')
             for i, (subject, topic, question, options, index, hint) in enumerate(rows, 17)]
Path(__file__).with_name('early_learning.json').write_text(
    json.dumps(questions, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
