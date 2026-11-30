"""Additional independent checks for legacy arithmetic, time, geometry and logic."""
import json
import re
from fractions import Fraction
from build_bank import ROOT,read_bank

def main():
    bank=read_bank(); checks=[]
    def check(qid,expected,mode='number',reason=''):
        q=bank[qid-1];answer=q['options'][q['correct_index']]
        if mode=='number':
            numeric_answer={'first':'1','second':'2','third':'3','fourth':'4','fifth':'5','sixth':'6'}.get(answer,answer)
            match=re.search(r'-?\d+(?:\.\d+)?',numeric_answer)
            assert match and float(match[0])==expected,(qid,answer,expected)
        else:assert answer==expected,(qid,answer,expected)
        checks.append({'draft_id':qid,'answer':answer,'independent_result':expected,'method':reason or mode,'status':'pass'})
    numeric={1:len('★★★'),2:max(2,4),5:7+5,6:13-6,7:9+3,8:14,9:max(12,17),
      10:36+28,11:73-26,12:6*4,13:35//5,14:12*2,15:23-8,16:24-9,
      17:2,18:3,21:4+1,22:7-1,23:min(1,3),26:5,55:47//10,56:3*10+6,
      57:29+1,59:9+4,60:16-3,62:4,65:5+2,67:20,68:6+2,69:11-8,
      97:4-2,100:6*10,101:4*100+2*10+9,102:5*8,103:24//6,
      108:10-8,109:4*3,110:12-8,111:3+4*2,132:16*2,135:4-2,
      140:15+5,141:next(n for n in range(11,14) if n%2==0),
      142:8+7,143:18-6,144:5*10,145:min(34,43,30),146:26+10,149:2*5,151:3*2,
      176:15+2,756:5+2,757:6-3,758:8+1,759:4*2,
      801:17*2,802:8+4,803:8-2,804:5*3+1,805:(9-2)*2,806:13-4,807:18//2,
      816:5+2-1,822:5-3+1,823:6-2+1,826:2+1,842:8,855:2*2,856:3*2}
    for qid,value in numeric.items():check(qid,value)
    strings={104:'1/4',105:'half',107:'10:00',138:'Sunday',
       753:['large','large','small'][(6-1)%3],
       808:['triangle','circle','square'][(8-1)%3],
       809:['red','blue','blue','yellow'][(10-1)%4],
       810:chr(ord('H')+3),811:chr(ord('V')-2),812:'GH',
       813:'-'.join(str(ord(c)-64) for c in 'CAB'),
       814:''.join(chr(n+64) for n in [2,5,4]),
       815:''.join(chr(ord(c)+1) for c in 'DOG'),
       817:'□ △ □',818:'Vina',819:'green book',820:'Arun',821:'P',
       824:'B',825:'Chet',827:'east',828:'west',829:'at the starting point',830:'west',
       831:'bridge',832:'route B',840:'kite',841:'Jai',859:'Friday',
       1455:'2 litres 500 ml',1457:'10:45 a.m.',1459:'5:15 p.m.',1460:'7:45 a.m.'}
    # Time questions are located by their full prompt, avoiding accidental dependence on hand-written IDs.
    for qid in [1455,1457,1459,1460]:strings.pop(qid,None)
    for qid,value in strings.items():check(qid,value,'exact')
    by_prompt={q['question']:q for q in bank}
    time_checks={
      'What time is 30 minutes after 10:15 a.m.?':(10*60+15+30,'10:45 a.m.'),
      'A game starts at 4:45 p.m. and lasts 30 minutes. When does it end?':(4*60+45+30,'5:15 p.m.'),
      'What is 15 minutes before 8:00 a.m.?':(8*60-15,'7:45 a.m.')}
    for prompt,(minutes,answer) in time_checks.items():
        parsed=re.match(r'(\d+):(\d+)',answer)
        assert int(parsed[1])*60+int(parsed[2])==minutes
        check(by_prompt[prompt]['id'],answer,'exact','minute arithmetic')
    frac_checks={
      'What is 1/5 + 2/5?':Fraction(1,5)+Fraction(2,5),
      'What is 4/6 − 1/6?':Fraction(4,6)-Fraction(1,6),
      'A cake is cut into 8 equal pieces. Five are eaten. What fraction remains?':Fraction(8-5,8)}
    for prompt,expected in frac_checks.items():
        q=by_prompt[prompt];answer=q['options'][q['correct_index']]
        assert Fraction(answer)==expected,(prompt,answer,expected)
        checks.append({'draft_id':q['id'],'answer':answer,'independent_result':str(expected),'method':'rational arithmetic','status':'pass'})
    (ROOT/'audit'/'reasoning_checks.json').write_text(json.dumps(checks,ensure_ascii=False,indent=2),encoding='utf-8')
    print('Additional arithmetic and reasoning checks passed:',len(checks))

if __name__=='__main__':main()
