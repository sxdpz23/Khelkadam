"""Additional questions for ages 8–9."""
import json
from pathlib import Path

rows = [
 ('Math','Place value','What is the value of 6 in 364?',['6','60','600','64'],1,'Look at the tens place.'),
 ('Math','Place value','Which number has 4 hundreds, 2 tens and 9 ones?',['429','492','249','942'],0,'Write the hundreds, tens and ones in order.'),
 ('Math','Multiplication','There are 5 rows of 8 chairs. How many chairs are there?',['13','30','40','45'],2,'Think of five equal groups of eight.'),
 ('Math','Division','24 pencils are shared equally among 6 children. How many does each child get?',['3','4','5','6'],1,'Which number times 6 gives 24?'),
 ('Math','Fractions','A roti is cut into 4 equal parts. You eat 1 part. What fraction did you eat?',['1/4','1/2','3/4','4/4'],0,'One part is taken from four equal parts.'),
 ('Math','Fractions','Which is larger: half of a roti or a quarter of the same roti?',['half','quarter'],0,'Imagine cutting the same roti into two or four equal pieces.'),
 ('Math','Measurement','Which unit is suitable for measuring the length of a pencil?',['centimetres','kilograms','litres','hours'],0,'A pencil is much shorter than a metre.'),
 ('Math','Time','A class starts at 9:00 and lasts one hour. When does it end?',['9:30','10:00','10:30','11:00'],1,'Move the hour hand forward once.'),
 ('Math','Money','A pencil costs ₹8. You pay with ₹10. How much change should you get?',['₹1','₹2','₹8','₹18'],1,'Subtract the price from the amount paid.'),
 ('Math','Perimeter','A square has sides of 3 cm. What is the total length around it?',['6 cm','9 cm','12 cm','15 cm'],2,'Add all four equal sides.'),
 ('Math','Data','A shop sold 12 red kites and 8 blue kites. How many more red kites were sold?',['2','4','8','20'],1,'Find the difference between the two counts.'),
 ('Math','Operations','What is 3 + 4 × 2?',['11','14','15','16'],0,'Multiply before adding.'),
 ('Language/English','Nouns','Which word names a place?',['market','quickly','happy','jump'],0,'Think of a place where people buy things.'),
 ('Language/English','Verbs','Which word tells what someone does?',['run','green','table','soft'],0,'It is an action word.'),
 ('Language/English','Adjectives','Which word describes the mango in “a ripe mango”?',['ripe','mango','a','and'],0,'Look for the word that tells what the mango is like.'),
 ('Language/English','Articles','Which indefinite article fits before “elephant”?',['a','an'],1,'Listen to the first sound in elephant.'),
 ('Language/English','Tenses','Choose the word that completes the sentence: Yesterday, we __ to the park.',['go','went','going','goes'],1,'Yesterday tells you the action is in the past.'),
 ('Language/English','Pronouns','Aarav and I made a kite. __ flew it together.',['We','He','She','It'],0,'Choose a word that includes the speaker and Aarav.'),
 ('Language/English','Punctuation','Which sentence is a question?',['Where is the bus?','The bus is here.','The bus is red.','Here comes the bus!'],0,'Look for the sentence asking for information.'),
 ('Language/English','Vocabulary','What does “enormous” mean?',['very big','very small','very slow','very quiet'],0,'It describes something much larger than usual.'),
 ('Language/English','Comprehension','Tara carried an umbrella because clouds filled the sky. What weather did she expect?',['rain','snow indoors','a hot stove','an earthquake'],0,'An umbrella can keep her dry.'),
 ('Language/English','Alphabetical order','Which word comes first in a dictionary?',['apple','ball','cat','dog'],0,'Compare the first letters.'),
 ('EVS/General Awareness','Air','What do people need from the air to breathe?',['oxygen','soil','sand','plastic'],0,'It is a gas that supports life.'),
 ('EVS/General Awareness','Water','Why should we turn off a leaking tap after use and report the leak?',['to save water','to make more waste','to heat the water','to colour the water'],0,'Think about water that would otherwise be wasted.'),
 ('EVS/General Awareness','Soil','Which part of a plant usually holds it in the soil?',['roots','flowers','fruits','petals'],0,'Look below the ground.'),
 ('EVS/General Awareness','Sun, Earth and Moon','What gives Earth most of its daylight?',['the Sun','the Moon','a streetlight','a candle'],0,'It is the star at the centre of our solar system.'),
 ('EVS/General Awareness','Plants','What do green leaves use sunlight for?',['making food','making plastic','making stones','making clouds'],0,'Plants use light, water and air in this process.'),
 ('EVS/General Awareness','Animals','Why do fish have gills?',['to take oxygen from water','to walk on land','to chew leaves','to hear music'],0,'Think about how a fish breathes.'),
 ('EVS/General Awareness','Waste','Which item can often be composted?',['fruit peel','glass bottle','metal spoon','plastic wrapper'],0,'It comes from food and can break down naturally.'),
 ('EVS/General Awareness','Health','Why do we need a varied diet?',['different foods provide different nutrients','one food has every nutrient we need','food is only for taste','water replaces every food'],0,'Think about the different jobs nutrients do.'),
 ('EVS/General Awareness','Community','What does a postal worker help deliver?',['letters','rain','electricity','sunlight'],0,'Think of envelopes and parcels.'),
 ('EVS/General Awareness','Safety','What should you do if you find a damaged electric wire?',['tell an adult and stay away','touch the wire','pour water on it','pull it'],0,'Electricity can be dangerous.'),
 ('Logic','Patterns','What comes next: 2, 4, 8, 16, __?',['18','24','32','34'],2,'Each term is twice the one before it.'),
 ('Logic','Classification','Which item is different?',['rose','lotus','mango','marigold'],2,'Three are flowers; one is a fruit.'),
 ('Logic','Relationships','A caterpillar becomes a butterfly. A tadpole becomes a __.',['frog','fish','bird','snail'],0,'It grows legs as it develops.'),
 ('Logic','Order','Four children stand in a line. Meera is first and Ali is last. How many children stand between them?',['1','2','3','4'],1,'Remove the first and last from the count.'),
 ('Logic','Deduction','Every square is a rectangle. This shape is a square. What must it also be?',['a rectangle','a circle','a triangle','an oval'],0,'Use the first sentence as a rule.'),
 ('Logic','Sequences','Which happens first when growing a bean plant?',['plant a seed','pick a ripe bean','see a flower','harvest seeds'],0,'The plant starts from something small in the soil.'),
 ('Logic','Calendar','If today is Friday, what day will it be two days later?',['Saturday','Sunday','Monday','Thursday'],1,'Count forward one day at a time.'),
 ('Logic','Comparisons','A box is heavier than a book. The book is heavier than a leaf. Which is lightest?',['box','book','leaf'],2,'Compare the book and leaf first.'),
 ('Logic','Patterns','Which number is missing: 5, 10, 15, __, 25?',['18','20','21','30'],1,'Count in steps of five.'),
 ('Logic','Problem solving','You need 12 cups for a class. Each tray holds 4 cups. How many full trays do you need?',['2','3','4','6'],1,'Share 12 into equal groups of 4.'),
]

questions = [dict(id=i, age_group='8-9', subject=subject, topic=topic, question=question,
                  options=options, correct_index=index, hint=hint, source='generated')
             for i, (subject, topic, question, options, index, hint) in enumerate(rows, 100)]
Path(__file__).with_name('older_learning.json').write_text(
    json.dumps(questions, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
