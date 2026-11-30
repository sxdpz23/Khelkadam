"""Export the final bank and a paginated, bookmarked answer-and-hint PDF."""
import hashlib
import json
from collections import Counter
from pathlib import Path
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (SimpleDocTemplate, Paragraph, Spacer, PageBreak,
                               KeepTogether, Table, TableStyle)
from build_bank import ROOT, TARGET, read_bank

OUT=ROOT.parent/'output'
PDFDIR=OUT/'pdf'
AGES=['3-5','6-7','8-9']
SUBJECTS=list(TARGET)
NAVY=colors.HexColor('#173247')
TEAL=colors.HexColor('#17685F')
GRAY=colors.HexColor('#536371')
PALE=colors.HexColor('#EAF4EF')

def fonts():
    for name,path in [('Quiz','arial.ttf'),('QuizBold','arialbd.ttf'),('QuizItalic','ariali.ttf'),('QuizSymbols','seguisym.ttf')]:
        pdfmetrics.registerFont(TTFont(name,str(Path('C:/Windows/Fonts')/path)))
    pdfmetrics.registerFontFamily('Quiz',normal='Quiz',bold='QuizBold',italic='QuizItalic',boldItalic='QuizBold')

def safe(text,font='Quiz'):
    # Keep mathematical minus; normalize typographic dashes for portable PDF text.
    text=str(text).replace('\u2011','-').replace('\u2013','-').replace('\u2014','-')
    out=[]
    available=pdfmetrics.getFont(font).face.charWidths
    fallback=pdfmetrics.getFont('QuizSymbols').face.charWidths
    for ch in text:
        if ord(ch) in available or ch in '\n\t':out.append(escape(ch))
        elif ord(ch) in fallback:out.append('<font name="QuizSymbols">'+escape(ch)+'</font>')
        else:raise ValueError(f'Missing glyph {ch!r} U+{ord(ch):04X}')
    return ''.join(out)

class QuizDoc(SimpleDocTemplate):
    def afterFlowable(self,f):
        if hasattr(f,'bookmark'):
            title,key,level=f.bookmark
            self.canv.bookmarkPage(key)
            self.canv.addOutlineEntry(title,key,level=level,closed=False)

def footer(canvas,doc):
    w,h=A4
    canvas.saveState()
    canvas.setStrokeColor(colors.HexColor('#D8E0E5'))
    canvas.line(42,37,w-42,37)
    canvas.setFont('Quiz',8)
    canvas.setFillColor(GRAY)
    canvas.drawString(42,24,'Khelkadam | Curriculum question bank')
    canvas.drawRightString(w-42,24,str(doc.page))
    if doc.page>1:
        canvas.setFont('Quiz',8)
        canvas.drawString(42,h-27,'1,500 questions | Answers and clues included')
    canvas.restoreState()

def main():
    OUT.mkdir(exist_ok=True);PDFDIR.mkdir(exist_ok=True);fonts()
    original=read_bank()
    ordered=sorted(original,key=lambda q:(AGES.index(q['age_group']),SUBJECTS.index(q['subject']),q['id']))
    bank=[];mapping=[]
    for new_id,record in enumerate(ordered,1):
        mapping.append({'draft_id':record['id'],'final_id':new_id})
        bank.append(dict(record,id=new_id))
    assert len(bank)==1500
    for age in AGES:
        assert Counter(q['subject'] for q in bank if q['age_group']==age)==Counter(TARGET)
    json_path=OUT/'quiz_1500.json'
    json_path.write_text(json.dumps(bank,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    (ROOT/'audit'/'id_mapping.json').write_text(json.dumps(mapping,indent=2),encoding='utf-8')
    batchdir=ROOT/'final_batches';batchdir.mkdir(exist_ok=True)
    for start in range(0,1500,50):
        (batchdir/f'batch_{start//50+1:02}.json').write_text(json.dumps(bank[start:start+50],ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    styles={
      'title':ParagraphStyle('title',fontName='QuizBold',fontSize=30,leading=35,textColor=NAVY,spaceAfter=12),
      'subtitle':ParagraphStyle('subtitle',fontName='Quiz',fontSize=15,leading=21,textColor=TEAL,spaceAfter=16),
      'body':ParagraphStyle('body',fontName='Quiz',fontSize=10.5,leading=15,textColor=NAVY,spaceAfter=10),
      'age':ParagraphStyle('age',fontName='QuizBold',fontSize=23,leading=29,textColor=NAVY,spaceAfter=10,keepWithNext=True),
      'subject':ParagraphStyle('subject',fontName='QuizBold',fontSize=15,leading=20,textColor=TEAL,spaceBefore=10,spaceAfter=13,keepWithNext=True),
      'meta':ParagraphStyle('meta',fontName='QuizBold',fontSize=8,leading=10.5,textColor=TEAL,spaceAfter=5),
      'question':ParagraphStyle('question',fontName='QuizBold',fontSize=10.2,leading=14,textColor=NAVY,spaceAfter=6),
      'option':ParagraphStyle('option',fontName='Quiz',fontSize=9.5,leading=12.5,textColor=NAVY,spaceAfter=3),
      'answer':ParagraphStyle('answer',fontName='QuizBold',fontSize=9,leading=12,textColor=TEAL),
      'hint':ParagraphStyle('hint',fontName='QuizItalic',fontSize=9,leading=12,textColor=GRAY,spaceBefore=5),
      'small':ParagraphStyle('small',fontName='Quiz',fontSize=9,leading=12.5,textColor=GRAY,spaceAfter=8),
    }
    def para(text,style='body'):return Paragraph(safe(text,styles[style].fontName),styles[style])
    story=[Spacer(1,35),para('Khelkadam','subtitle'),para('1,500 questions\nfor growing minds'.replace('\n',' '),'title'),
      para('Ages 3-5, 6-7 and 8-9','subtitle'),
      para('Multiple-choice questions with answers and helpful clues. A complete review edition for educators, parents and educational-game content teams.'),Spacer(1,12)]
    rows=[['Age group','Math','English','EVS','Logic','Total']]
    rows += [[age+' yrs','200','120','110','70','500'] for age in AGES]
    rows += [['Total','600','360','330','210','1,500']]
    table=Table(rows,colWidths=[115,65,75,65,65,65],hAlign='LEFT')
    table.setStyle(TableStyle([('FONTNAME',(0,0),(-1,0),'QuizBold'),('FONTNAME',(0,1),(-1,-1),'Quiz'),
      ('FONTSIZE',(0,0),(-1,-1),10),('TEXTCOLOR',(0,0),(-1,0),colors.white),('BACKGROUND',(0,0),(-1,0),NAVY),
      ('BACKGROUND',(0,1),(-1,-2),colors.HexColor('#F2F6F8')),('BACKGROUND',(0,-1),(-1,-1),PALE),
      ('FONTNAME',(0,-1),(-1,-1),'QuizBold'),('TOPPADDING',(0,0),(-1,-1),10),('BOTTOMPADDING',(0,0),(-1,-1),10)]))
    story += [table,Spacer(1,25),para('Using this bank','subject'),
      para('Each question has 2-4 choices, exactly one correct answer and one clue. Answers are labelled in a green band. Use the clue before revealing the answer.'),
      para('Use adult read-aloud support for preschoolers and children still learning to read. Each age band spans a range of readiness; start with familiar topics and move gradually to harder questions.'),
      para('Question IDs: 1-500 for ages 3-5; 501-1000 for ages 6-7; 1001-1500 for ages 8-9. PDF bookmarks open each age group and subject. The accompanying JSON uses the same question IDs and choices.'),
      para('Curriculum basis: supplied Balbharati contents-page references, supplemented with age-appropriate early-learning milestones and clearly identified extensions. Source and adaptation notes are at the end.','small')]
    pagewidth=A4[0]-84-12  # account for the frame's internal padding
    for age in AGES:
        story.append(PageBreak())
        heading=para(f'Ages {age} years','age');heading.bookmark=(f'Ages {age}',f'age-{age}',0);story.append(heading)
        story.append(para('500 questions | Math 200 | English 120 | EVS 110 | Logic 70','small'))
        for subject in SUBJECTS:
            group=[q for q in bank if q['age_group']==age and q['subject']==subject]
            heading=para(subject,'subject');heading.bookmark=(subject,f'{age}-{subject}',1);story.append(heading)
            for q in group:
                block=[para(f"Q{q['id']:04d} | {q['subject']} | {q['topic']}",'meta'),para(q['question'],'question')]
                for idx,option in enumerate(q['options']):block.append(para(f'{chr(65+idx)}. {option}','option'))
                ci=q['correct_index'];answer=para(f"Answer {chr(65+ci)}: {q['options'][ci]}",'answer')
                band=Table([[answer]],colWidths=[pagewidth-2],hAlign='LEFT')
                band.setStyle(TableStyle([('BACKGROUND',(0,0),(-1,-1),PALE),('LEFTPADDING',(0,0),(-1,-1),8),
                  ('RIGHTPADDING',(0,0),(-1,-1),8),('TOPPADDING',(0,0),(-1,-1),5),('BOTTOMPADDING',(0,0),(-1,-1),5)]))
                block += [Spacer(1,3),band,para('Clue: '+q['hint'],'hint'),Spacer(1,15)]
                story.append(KeepTogether(block))
    story.append(PageBreak())
    h=para('Sources and adaptation notes','age');h.bookmark=('Sources and adaptation notes','sources',0);story.append(h)
    for text in [
      'The supplied age6-7.pdf contains four scanned contents pages, including mathematics and English topic lists. The supplied age 7-8.pdf contains six contents pages covering EVS, English, physical education, work education and the arts. These are topic references, not complete lesson texts or a verified current official curriculum edition.',
      'For ages 3-5, the bank uses standard early-learning skills. For ages 6-7, it follows the younger reference themes and introductory numeracy. For ages 8-9, it adapts the second reference and extends mathematics to multiplication, division, simple fractions, measurement and multi-step reasoning; grammar and selected science concepts are also extensions.',
      'The supplied HTML has zero fixed stored questions. It generates questions dynamically using 16 templates. The bank preserves one representative, standardized instance per template: 4 for ages 3-5, 5 for ages 6-7 and 7 for ages 8-9. Those 16 records use source=html_existing; the remaining 1,484 use source=generated. These are representative template instances, not an enumeration of every random output.',
      'Standardization embeds necessary visual or sequence information in the question text, converts answers into a zero-based correct_index, retains 2-4 distinct choices and repairs repeated-choice odd-one-out formatting. Some wording and clues are clarified to ensure one defensible answer.',
      'Language is English, with Indian currency and familiar Indian settings. Repeated broad skills are intentional; items assess different facts, stimuli, operations or representations. Equivalent rewordings and duplicate exercises were checked during editorial review. This edition includes solutions for review; hide the answer band when using it directly with children.'
    ]:story.append(para(text))
    story.append(para('Selected factual cross-checks','subject'))
    refs=[('UNESCO: Ajanta Caves','https://whc.unesco.org/en/list/242'),
          ('WHO: Healthy diet','https://www.who.int/news-room/fact-sheets/detail/healthy-diet'),
          ('CDC: Handwashing as a family activity','https://www.cdc.gov/clean-hands/prevention/index.html'),
          ('NASA: Moonlight','https://science.nasa.gov/moon/moonlight/'),
          ('NASA/JPL: Shadows and Earth rotation','https://nightsky.jpl.nasa.gov/documents/882/0ShadowsManual.pdf'),
          ('American Academy of Ophthalmology: Looking at the Sun','https://www.aao.org/eye-health/ask-ophthalmologist-q/new-question-from-1-6-2023-4-53-48-pm'),
          ('Mumbai City administration: City information','https://mumbaicity.gov.in/en/home11/')]
    for title,url in refs:
        story.append(Paragraph(f'<a href="{escape(url)}" color="#17685F">{safe(title)}</a>',styles['small']))
    path=PDFDIR/'quiz_1500.pdf'
    doc=QuizDoc(str(path),pagesize=A4,rightMargin=42,leftMargin=42,topMargin=47,bottomMargin=49,
                title='Khelkadam - 1500 curriculum questions',author='Khelkadam curriculum content',
                subject='500 MCQs per age group, with answers and hints',pageCompression=1)
    doc.build(story,onFirstPage=footer,onLaterPages=footer)
    print(json.dumps({'json':str(json_path),'pdf':str(path),'records':len(bank),
                     'json_sha256':hashlib.sha256(json_path.read_bytes()).hexdigest()},indent=2))

if __name__=='__main__':main()
