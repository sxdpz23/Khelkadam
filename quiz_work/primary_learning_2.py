"""Additional varied questions for ages 6–7."""
import json
from pathlib import Path

rows = [
 ('Math','Addition','A box has 8 red crayons and 7 blue crayons. How many crayons are in the box?',['14','15','16','17'],1,'Count on 7 from 8.'),
 ('Math','Subtraction','There were 18 biscuits. Six were eaten. How many are left?',['11','12','13','14'],1,'Count back 6 from 18.'),
 ('Math','Place value','Which number has 5 tens and no ones?',['5','50','15','55'],1,'Put zero in the ones place.'),
 ('Math','Ordering','Which is the smallest number: 34, 43 or 30?',['34','43','30'],2,'Compare the tens first, then the ones.'),
 ('Math','Counting','What is 10 more than 26?',['16','27','36','46'],2,'Add one more ten.'),
 ('Math','Measurement','Which is usually heavier?',['a watermelon','a feather'],0,'Think about which is harder to lift.'),
 ('Math','Time','What comes after evening?',['night','morning','noon','afternoon'],0,'Think about when people usually go to bed.'),
 ('Math','Money','How much are two ₹5 coins worth together?',['₹2','₹5','₹10','₹15'],2,'Add the two coin values.'),
 ('Math','Shapes','Which object is shaped most like a sphere?',['ball','book','door','sheet of paper'],0,'Think of a solid object that rolls in many directions.'),
 ('Math','Equal groups','There are 3 plates with 2 laddus on each plate. How many laddus are there?',['5','6','8','9'],1,'Count two for each plate.'),
 ('Language/English','Spelling','Which spelling names a small animal that says woof?',['dog','dgo','god','ogd'],0,'The word starts with d and ends with g.'),
 ('Language/English','Word meaning','Which word means the opposite of noisy?',['quiet','loud','bright','fast'],0,'Think of a library where people speak softly.'),
 ('Language/English','Rhyming','Which word rhymes with cake?',['lake','cook','look','lick'],0,'Listen to the ending sound.'),
 ('Language/English','Alphabet','Which letter comes before P?',['N','O','Q','R'],1,'Say the alphabet ending at P.'),
 ('Language/English','Sentences','Choose the word that completes the sentence: The baby is __.',['sleeping','sleep','sleeps','slept'],0,'The word follows “is”.'),
 ('Language/English','Naming words','Which word names an animal?',['rabbit','run','round','read'],0,'It has long ears and can hop.'),
 ('Language/English','Action words','Which word tells an action?',['dance','yellow','chair','soft'],0,'You can do this action to music.'),
 ('Language/English','Comprehension','Amit put on boots because it was raining. Why did he wear them?',['to keep his feet dry','to help him fly','to sleep','to eat lunch'],0,'Think about what rain makes wet.'),
 ('Language/English','Polite words','You accidentally bump into a friend. What can you say?',['Sorry','Good night','Welcome home','Happy birthday'],0,'Choose words that acknowledge the accident.'),
 ('Language/English','Plural words','Which word means more than one tree?',['trees','tree','treeing','treed'],0,'Many naming words add s.'),
 ('EVS/General Awareness','Plants','Which part of a plant can grow into a new plant?',['seed','stone','plastic cap','paper clip'],0,'It is often found inside a fruit.'),
 ('EVS/General Awareness','Animals','Which animal lives in water?',['fish','camel','monkey','goat'],0,'It swims using fins.'),
 ('EVS/General Awareness','Senses','Which sense helps you notice that a lemon tastes sour?',['taste','hearing','sight','touch'],0,'Your tongue helps with this sense.'),
 ('EVS/General Awareness','Safety','What should you do if you are lost in a crowded place?',['ask a trusted adult or uniformed helper for help','go away with a stranger','hide in traffic','run across the road'],0,'Look for someone who can help you contact your family.'),
 ('EVS/General Awareness','Family','Who is your mother’s mother?',['grandmother','sister','daughter','aunt'],0,'She is one of your grandparents.'),
 ('EVS/General Awareness','Environment','Where should a banana peel go?',['a suitable food-waste bin','the middle of the road','a river','a classroom desk'],0,'Put waste in an appropriate bin.'),
 ('EVS/General Awareness','Clothing','What can protect your head from the Sun?',['a hat','a sock','a shoe','a mitten'],0,'You wear it on your head.'),
 ('EVS/General Awareness','Transport','Where does a train usually travel?',['on tracks','on water','in the sky','under a desk'],0,'Look for the pair of rails.'),
 ('EVS/General Awareness','Food','Which drink is best for quenching thirst during the day?',['clean water','paint','soapy water','ink'],0,'Choose something safe to drink.'),
 ('EVS/General Awareness','Day and night','What do we usually see in a clear daytime sky?',['the Sun','a streetlamp','a bedroom ceiling','a torch'],0,'It gives us daylight.'),
 ('Logic','Patterns','What comes next: red, blue, red, blue, __?',['red','green','yellow','black'],0,'The two colours take turns.'),
 ('Logic','Odd one out','Which does not belong with the others?',['pencil','eraser','ruler','banana'],3,'Three are used for schoolwork.'),
 ('Logic','Sequences','What usually happens just before you eat an orange?',['peel it','plant its seed','watch it grow','pick a flower'],0,'Remove the outside covering.'),
 ('Logic','Matching','Which object goes with writing on a blackboard?',['chalk','pillow','fork','soap'],0,'Teachers can make marks with it.'),
 ('Logic','Patterns','What is missing: 11, 13, 15, __, 19?',['16','17','18','20'],1,'Count forward by twos.'),
 ('Logic','Classification','Which group contains only fruits?',['apple, mango, banana','apple, chair, mango','spoon, mango, cup','banana, shoe, apple'],0,'All the items should be foods that grow on plants.'),
 ('Logic','Direction','A ball rolls into a box. Where is it now?',['inside the box','above the box','behind the Sun','under the floor'],0,'Think about the word “into”.'),
 ('Logic','Reasoning','All three cups are empty. Is there water in any of the cups?',['yes','no'],1,'What does empty mean?'),
 ('Logic','Comparisons','A ribbon is longer than a string. Which is shorter?',['ribbon','string'],1,'Compare the two lengths.'),
 ('Logic','Sequences','To write your name on a blank card, what must you do first?',['pick up a pencil','put the finished card away','read the name you wrote','erase the name you wrote'],0,'You need something to write with.'),
]

questions = [dict(id=i, age_group='6-7', subject=subject, topic=topic, question=question,
                  options=options, correct_index=index, hint=hint, source='generated')
             for i, (subject, topic, question, options, index, hint) in enumerate(rows, 142)]
Path(__file__).with_name('primary_learning_2.json').write_text(
    json.dumps(questions, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
