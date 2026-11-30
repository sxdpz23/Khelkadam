"""Additional questions for ages 6–7."""
import json
from pathlib import Path

rows = [
 ('Math','Place value','In 47, how many tens are there?',['4','7','40','47'],0,'Look at the digit in the tens place.'),
 ('Math','Place value','What number has 3 tens and 6 ones?',['36','63','9','30'],0,'Put the tens digit before the ones digit.'),
 ('Math','Number order','Which number comes between 29 and 31?',['28','30','32','33'],1,'Count forward from 29.'),
 ('Math','Ordering','Which list goes from smallest to largest?',['14, 18, 21','21, 18, 14','18, 14, 21','14, 21, 18'],0,'The numbers should get bigger each time.'),
 ('Math','Addition','There are 9 birds in a tree. 4 more join them. How many birds are there now?',['12','13','14','15'],1,'Count on 4 from 9.'),
 ('Math','Subtraction','A basket has 16 mangoes. 3 are eaten. How many are left?',['12','13','14','19'],1,'Count back 3 from 16.'),
 ('Math','Shapes','Which shape has three straight sides?',['triangle','circle','square','oval'],0,'Count the sides.'),
 ('Math','Shapes','How many corners does a rectangle have?',['2','3','4','5'],2,'Trace around its edges and count the turns.'),
 ('Math','Measurement','Which is usually longer?',['a pencil','a school bus'],1,'Imagine them side by side.'),
 ('Math','Time','Which day comes after Monday?',['Sunday','Tuesday','Friday','Saturday'],1,'Say the days of the week in order.'),
 ('Math','Money','You have one ₹5 coin and one ₹2 coin. How much money is that?',['₹3','₹5','₹7','₹10'],2,'Add the values on the coins.'),
 ('Math','Data','A child has 2 red blocks and 5 blue blocks. Which colour has more blocks?',['red','blue'],1,'Compare the two counts.'),
 ('Math','Number names','Which number is written as twenty?',['12','20','22','30'],1,'It has two tens and no ones.'),
 ('Math','Skip counting','Count by twos: 2, 4, 6, __.',['7','8','9','10'],1,'Add 2 to the last number.'),
 ('Math','Addition and subtraction','Which number makes 8 + __ = 11?',['2','3','4','5'],1,'Count from 8 up to 11.'),
 ('Language/English','Alphabet','Which letter comes between H and J?',['G','I','K','L'],1,'Say the alphabet from H.'),
 ('Language/English','Vowels','Which letter is a vowel?',['B','E','T','S'],1,'Think of A, E, I, O and U.'),
 ('Language/English','Phonics','Which word begins with the same sound as fish?',['fan','sun','cat','dog'],0,'Listen to the first sound.'),
 ('Language/English','Rhyming','Which word rhymes with light?',['night','late','let','lot'],0,'Listen to the end of each word.'),
 ('Language/English','Opposites','What is the opposite of open?',['closed','wide','clean','soft'],0,'Think of a door that is not open.'),
 ('Language/English','Vocabulary','Which word names a person who teaches children?',['teacher','farmer','driver','tailor'],0,'Think of someone in a classroom.'),
 ('Language/English','Simple sentences','Choose the missing word: The birds __ in the sky.',['fly','swim','dig','sleep'],0,'Birds use their wings.'),
 ('Language/English','Punctuation','Which mark goes at the end of a question?',['?','. ', ',','!'],0,'It looks like a curved hook above a dot.'),
 ('Language/English','Plural words','What is the plural of book?',['books','booked','booking','booker'],0,'More than one book needs an s.'),
 ('Language/English','Pronouns','Riya has a bag. __ carries it to school.',['She','He','They','It'],0,'Choose a word that can refer to Riya.'),
 ('EVS/General Awareness','Body and senses','Which body part helps you see a rainbow?',['eyes','ears','nose','tongue'],0,'You use them to look at colours.'),
 ('EVS/General Awareness','Health','When should you wash your hands?',['before eating','only after sleeping','only on Sundays','never'],0,'Think about keeping food clean.'),
 ('EVS/General Awareness','Plants','Which part of a plant usually grows under the soil?',['root','flower','leaf','fruit'],0,'It takes in water from the ground.'),
 ('EVS/General Awareness','Animals','Which animal gives birth to live young?',['cow','hen','butterfly','frog'],0,'Think of the farm animal that feeds its calf milk.'),
 ('EVS/General Awareness','Weather','Which clothes help keep you warm in winter?',['woollen sweater','raincoat only','swimsuit','thin scarf only'],0,'Choose something made for cold weather.'),
 ('EVS/General Awareness','Community helpers','Who helps put out a fire?',['firefighter','baker','tailor','painter'],0,'This person may arrive in a fire engine.'),
 ('EVS/General Awareness','Safety','What should you do before crossing a road?',['look both ways','close your eyes','run without looking','play on the road'],0,'Check for vehicles first.'),
 ('EVS/General Awareness','Water','How can you save water while brushing?',['turn off the tap','leave the tap running','play with the tap','fill the sink to the top'],0,'Use water only when you need it.'),
 ('EVS/General Awareness','Food','Which food comes from a plant?',['lentils','egg','milk','curd'],0,'Think about seeds that are cooked as dal.'),
 ('EVS/General Awareness','Homes','Which room is usually used for cooking?',['kitchen','bedroom','bathroom','balcony'],0,'Think of where a stove is kept.'),
 ('Logic','Patterns','What comes next: circle, square, square, circle, square, square, __?',['circle','square','triangle','star'],0,'Look at the repeating group of three.'),
 ('Logic','Sorting','Which one does not belong?',['bus','train','bicycle','banana'],3,'Three are ways to travel.'),
 ('Logic','Sequences','A seed grows into a plant. What happens before a flower appears?',['the seed sprouts','a ripe fruit falls','the plant makes a seed again','the fruit is eaten'],0,'Think of the first small shoot.'),
 ('Logic','Relationships','A puppy grows into a dog. A kitten grows into a __.',['cat','cow','goat','duck'],0,'Think of the kitten’s parent.'),
 ('Logic','Directions','Mina faces the door. She makes a half-turn. Which way does she face?',['away from the door','toward the door','toward the ceiling','toward the floor'],0,'A half-turn points her in the opposite direction.'),
 ('Logic','Reasoning','All the blocks in a box are blue. What colour is a block taken from the box?',['blue','red','yellow','green'],0,'The same colour is true for every block.'),
 ('Logic','Ordering','Put these in a useful order: wash hands, eat food, dry hands. What comes immediately before eating?',['dry hands','wash hands','sleep','play'],0,'After washing, hands are wet.'),
 ('Logic','Patterns','What comes next: 10, 8, 6, 4, __?',['2','3','5','7'],0,'Take away 2 each time.'),
 ('Logic','Comparisons','Asha is taller than Ben. Ben is taller than Chet. Who is shortest?',['Asha','Ben','Chet'],2,'Compare Chet with Ben first.'),
 ('Logic','Everyday reasoning','A book is too high to reach. What is a safe choice?',['ask an adult for help','climb an unsteady chair','throw a toy at it','pull the shelf'],0,'A grown-up can help you reach it safely.'),
]

questions = [dict(id=i, age_group='6-7', subject=subject, topic=topic, question=question,
                  options=[v.strip() for v in options], correct_index=index, hint=hint, source='generated')
             for i, (subject, topic, question, options, index, hint) in enumerate(rows, 55)]
Path(__file__).with_name('primary_learning.json').write_text(
    json.dumps(questions, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
