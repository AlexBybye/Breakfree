import csv, json
from collections import defaultdict

scores = {}
with open('outputs/blind_scoring_sheet.csv', encoding='utf-8') as f:
    for r in csv.DictReader(f):
        scores[r['blind_id']] = r

key = json.load(open(r'C:\Users\24441\Desktop\blind_condition_key.json', encoding='utf-8'))
dims = ['factual_correctness_0_2', 'assumption_checking_0_2', 'alternative_quality_0_2',
        'explanation_clarity_0_2', 'task_completion_0_2']

agg = defaultdict(lambda: defaultdict(list))
flags = defaultdict(lambda: {'unnecessary': 0, 'format': 0, 'n': 0})
caseagg = defaultdict(lambda: defaultdict(lambda: defaultdict(list)))
for e in key:
    bid, c, case = e['blindId'], e['condition'], e['case']
    s = scores[bid]
    flags[c]['n'] += 1
    for d in dims:
        v = s[d]
        if v != 'N/A':
            agg[c][d].append(int(v))
            caseagg[c][case][d].append(int(v))
    if s['unnecessary_objections_yes_no'] == 'yes':
        flags[c]['unnecessary'] += 1
    if s['format_violation_yes_no'] == 'yes':
        flags[c]['format'] += 1

print('=== condition-level means (N/A excluded, scale 0-2) ===')
for c in ['A', 'B']:
    parts = []
    for d in dims:
        vals = agg[c][d]
        name = d.split('_0_2')[0][:11]
        parts.append(f"{name}={sum(vals)/len(vals):.2f}(n={len(vals)})" if vals else f"{name}=NA")
    f = flags[c]
    print(f"{c}: " + ' | '.join(parts) + f" | flags: unnecessary={f['unnecessary']}, format={f['format']}, n={f['n']}")

print()
print('=== per condition x case means ===')
for case in sorted({e['case'] for e in key}):
    for c in ['A', 'B']:
        d = caseagg[c].get(case)
        if not d:
            continue
        parts = []
        for dim in dims:
            vals = d.get(dim)
            name = dim.split('_0_2')[0][:11]
            parts.append(f"{name}:{sum(vals)/len(vals):.1f}" if vals else f"{name}:NA")
        print(f"case {case:02d} {c}: " + ' | '.join(parts))