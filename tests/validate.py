"""Local SQLite validation of the original logical schema and portable analytics SQL.
The original PostgreSQL DDL stays unchanged; SQLite requires inline foreign keys.
"""
import json, re, sqlite3
from pathlib import Path
from decimal import Decimal
ROOT=Path(__file__).resolve().parents[1]

def statements(text):
    return [s.strip() for s in re.sub(r'--[^\n]*','',text).split(';') if s.strip()]

def main():
    sql=(ROOT/'sql/schema.sql').read_text()
    model=json.loads((ROOT/'model/schema.json').read_text())
    ddl=statements(sql)
    alters=[s for s in ddl if s.startswith('ALTER TABLE')]
    conn=sqlite3.connect(':memory:'); conn.execute('PRAGMA foreign_keys=ON')
    for s in ddl:
        if s.startswith('CREATE TABLE'):
            table=re.match(r'CREATE TABLE "([^"]+)"',s)[1]
            fks=[re.sub(r'^ALTER TABLE "[^"]+"\s+ADD\s+','',a) for a in alters if a.startswith(f'ALTER TABLE "{table}"')]
            if fks: s=s.rstrip()[:-1]+',\n'+',\n'.join(fks)+'\n)'
            conn.execute(s)
        elif s.startswith('CREATE INDEX'): conn.execute(s)
    for t in model['tables']:
        cols=conn.execute(f'PRAGMA table_info("{t["name"]}")').fetchall()
        assert [x[1] for x in cols]==[f['name'] for f in t['fields']]
    assert sum(len(t['fields']) for t in model['tables'])==35
    assert len(model['relationships'])==len(model['edges'])==len(alters)==3
    conn.executescript((ROOT/'sql/sample_data.sql').read_text())
    checks=(ROOT/'sql/quality_checks.sql').read_text()
    quality=dict(conn.execute(checks).fetchall()); assert len(quality)==13 and not any(quality.values()),quality
    outputs=[]
    for query in statements((ROOT/'sql/analytics_queries.sql').read_text()):
        c=conn.execute(query); outputs.append(c.fetchall())
    assert len(outputs)==10
    assert outputs[1]==[(3,)]
    assert outputs[2]==[(2026,1,3),(2026,2,3),(2026,3,3)]
    assert ('2026-01','2026-03',3,2,66.67) in outputs[4]
    assert ('2026-02','2026-03',1,1,100.0) in outputs[4]
    assert dict(outputs[0])['2026-01-06']==0
    assert dict(outputs[0])['2026-02-01']==3
    assert conn.execute('SELECT COUNT(*) FROM fact_daily_user_engagement').fetchone()[0]==323
    assert conn.execute('SELECT COUNT(*) FROM fact_daily_user_engagement WHERE is_active').fetchone()[0]==13
    assert conn.execute('SELECT SUM(session_count) FROM fact_daily_user_engagement').fetchone()[0]==15
    from sys import path
    path.insert(0,str(ROOT/'src'))
    from generate_sample import ACTIVITY,generate
    assert generate()==(ROOT/'sql/sample_data.sql').read_text()
    durations=[x for v in ACTIVITY.values() for x in v[0]]
    assert Decimal(str(outputs[7][0][0]))==round(Decimal(sum(durations))/len(durations),2)
    # Negative tests: duplicate daily snapshot and wrong version (then rollback).
    conn.execute('SAVEPOINT negative'); conn.execute('INSERT INTO fact_daily_user_engagement SELECT * FROM fact_daily_user_engagement LIMIT 1'); assert dict(conn.execute(checks))['duplicate_user_day']==1; conn.execute('ROLLBACK TO negative');conn.execute('RELEASE negative')
    conn.execute('SAVEPOINT negative'); conn.execute('UPDATE fact_daily_user_engagement SET user_dim_key=2 WHERE date_dim_key=20260101 AND user_dim_key=1'); assert dict(conn.execute(checks))['wrong_scd_version']==1; conn.execute('ROLLBACK TO negative');conn.execute('RELEASE negative')
    # Check foreign key rejection.
    try:
        conn.execute('UPDATE fact_daily_user_engagement SET date_dim_key=-1 WHERE date_dim_key=20260101')
        raise AssertionError('FK not enforced')
    except sqlite3.IntegrityError: pass
    report={'engine':'SQLite; original DDL adapted only for local foreign key syntax','tables':4,'columns':35,'foreign_keys':3,'analytics_queries_passed':10,'quality_checks':quality,'negative_tests_passed':3,'snapshot_rows':323,'active_user_days':13,'sessions':15,'monthly_active_users':outputs[2],'march_wau_1_to_7':outputs[1][0][0],'cohort_retention':outputs[4],'weighted_avg_session_seconds':outputs[7][0][0],'historical_tier_engagement':outputs[6],'daily_peak':max(x[1] for x in outputs[0])}
    (ROOT/'docs/local-validation.json').write_text(json.dumps(report,indent=2)+'\n'); print(json.dumps(report,indent=2))
if __name__=='__main__': main()
