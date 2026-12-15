"""Generate deterministic, fictional daily snapshots for Jan–Mar 2026."""
from datetime import date, timedelta
from itertools import product
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
START, END = date(2026, 1, 1), date(2026, 3, 31)
# Half-open SCD periods. User 101 upgrades; user 103 changes country.
USERS = [
    (1,101,'2026-01-01','free','IN','2026-01-01','2026-02-01',False),
    (2,101,'2026-01-01','premium','IN','2026-02-01',None,True),
    (3,102,'2026-01-03','free','US','2026-01-03',None,True),
    (4,103,'2026-01-05','free','IN','2026-01-05','2026-03-01',False),
    (5,103,'2026-01-05','free','GB','2026-03-01',None,True),
    (6,104,'2026-02-01','premium','IN','2026-02-01',None,True),
]
# (session durations in seconds, action count, flags: like/share/comment/create).
ACTIVITY = {
    (101,'2026-01-01'): ([60],1,(1,0,0,0)),
    (101,'2026-01-02'): ([120,240],3,(1,1,0,0)),
    (101,'2026-01-03'): ([180],2,(0,0,1,0)),
    (101,'2026-02-01'): ([300],4,(1,1,1,0)),
    (101,'2026-03-01'): ([240],2,(1,0,0,0)),
    (101,'2026-03-02'): ([180,300],5,(1,1,1,1)),
    (102,'2026-01-03'): ([90],1,(0,1,0,0)),
    (102,'2026-01-04'): ([120],0,(0,0,0,0)),
    (102,'2026-02-01'): ([180],1,(1,0,0,0)),
    (103,'2026-01-05'): ([120],1,(0,0,0,1)),
    (103,'2026-03-01'): ([60],1,(0,0,1,0)),
    (104,'2026-02-01'): ([300],2,(1,0,1,0)),
    (104,'2026-03-02'): ([240],2,(0,1,0,0)),
}

def literal(v):
    if v is None: return 'NULL'
    if isinstance(v,bool): return 'TRUE' if v else 'FALSE'
    if isinstance(v,str): return "'"+v.replace("'","''")+"'"
    return str(v)

def insert(table,rows):
    return 'INSERT INTO '+table+' VALUES\n'+',\n'.join('('+', '.join(map(literal,row))+')' for row in rows)+';\n'

def generate():
    dates=[]; facts=[]; junk=[]; user_rows=[]
    combos=list(product((0,1),repeat=4)); keys={v:i+1 for i,v in enumerate(combos)}
    for flags,k in keys.items():
        level=['none','light','moderate','heavy','heavy'][sum(flags)]
        junk.append((k,*map(bool,flags),level))
    for k,u,signup,tier,country,effective,end,current in USERS:
        user_rows.append((k,u,f'user{u}@example.invalid',signup,signup[:7],tier,country,effective,end,current))
    day=START
    while day<=END:
        s=day.isoformat(); key=int(day.strftime('%Y%m%d'))
        dates.append((key,s,day.strftime('%A'),day.day,day.isocalendar().week,day.month,day.strftime('%B'),(day.month-1)//3+1,day.year,day.weekday()>=5))
        for k,u,signup,tier,country,effective,end,current in USERS:
            if not (signup<=s and effective<=s and (end is None or s<end)): continue
            durations,actions,flags=ACTIVITY.get((u,s),([],0,(0,0,0,0)))
            n=len(durations)
            facts.append((key,k,keys[flags],bool(n),n,actions,round(sum(durations)/n,2) if n else None,'09:00:00' if n else None,('17:00:00' if n>1 else '09:00:00') if n else None))
        day+=timedelta(days=1)
    return '-- Synthetic complete calendar; load once into an empty schema. UTC days.\n'+ '\n'.join([insert('dim_date',dates),insert('dim_user',user_rows),insert('dim_engagement_junk',junk),insert('fact_daily_user_engagement',facts)])

if __name__=='__main__':
    path=ROOT/'sql/sample_data.sql'; path.write_text(generate()); print(path)
