"""Independently evaluate authored calculation checks; never execute arbitrary code."""
import ast
import json
import operator
import re
from collections import defaultdict
from pathlib import Path
from build_bank import ROOT,read_bank

OPS={ast.Add:operator.add,ast.Sub:operator.sub,ast.Mult:operator.mul,
     ast.Div:operator.truediv,ast.FloorDiv:operator.floordiv,ast.Mod:operator.mod}

def evaluate(node):
    if isinstance(node,ast.Expression):return evaluate(node.body)
    if isinstance(node,ast.Constant) and isinstance(node.value,(int,float,str)):return node.value
    if isinstance(node,ast.BinOp) and type(node.op) in OPS:return OPS[type(node.op)](evaluate(node.left),evaluate(node.right))
    if isinstance(node,ast.Call) and isinstance(node.func,ast.Name) and node.func.id in ['min','max']:
        return {'min':min,'max':max}[node.func.id](*[evaluate(a) for a in node.args])
    raise ValueError(ast.dump(node))

def main():
    bank=read_bank(); by_prompt={q['question']:q for q in bank}
    checks=[]; repeated=defaultdict(list)
    for path in sorted((ROOT/'authored').glob('*.txt')):
        for line in path.read_text(encoding='utf-8').splitlines()[1:]:
            if not line.strip() or line.startswith('#'):continue
            cells=[s.strip() for s in line.split('|')]
            if len(cells)!=6:continue
            topic,prompt,answer,others,hint,expression=cells
            tree=ast.parse(expression,mode='eval')
            expected=evaluate(tree)
            if isinstance(expected,str):
                assert answer==expected,(prompt,answer,expected)
            else:
                number=re.search(r'-?\d+(?:\.\d+)?',answer)
                assert number and float(number[0])==expected,(prompt,answer,expected)
            q=by_prompt[prompt]
            assert q['options'][q['correct_index']]==answer
            checks.append({'id':q['id'],'expression':expression,'expected':expected,'answer':answer,'status':'pass'})
            if isinstance(tree.body,ast.BinOp):
                repeated[ast.dump(tree,include_attributes=False)].append({'id':q['id'],'prompt':prompt})
    report={'computed_checks':len(checks),'checks':checks,
            'repeated_expressions_for_editorial_review':[v for v in repeated.values() if len(v)>1]}
    (ROOT/'audit'/'calculation_checks.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    print(json.dumps({'computed_checks':len(checks),'repeated_expressions_for_editorial_review':report['repeated_expressions_for_editorial_review']},ensure_ascii=True,indent=2))

if __name__=='__main__':main()
