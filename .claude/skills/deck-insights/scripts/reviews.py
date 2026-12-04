#!/usr/bin/env python3
"""What the user did with the findings Claude wrote in Deck's reviews.

Reads every review in <deck>/state/reviews/<project>/<id>.json and, for the
threads Claude opened in the last N days, counts per severity: accepted,
rejected, undecided, how long the comment was, and which follow-ups the user
asked for (the Example?, More context?, Possible fix?, Shorter. buttons, or a
question in their own words). A follow-up means the comment did not stand on
its own; a reject means it should not have been written.

Also lists the last session of each review (lastSession): how many findings
it wrote, and the ones that failed.

Prints one JSON object. Never prints a whole comment: the samples are cut to
140 characters, for the report to quote and the reader to open.

Usage: reviews.py [--days 30] [--deck ~/.deck]
"""
import argparse
import glob
import json
import os
import re
import statistics
import sys
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone

sys.dont_write_bytecode = True  # no __pycache__ next to the skill
sys.path.insert(0, os.path.dirname(__file__))
from digest import deck_home  # noqa: E402

BUTTONS = {
    'Example?': 'example',
    'More context?': 'context',
    'Possible fix?': 'fix',
    'Shorter.': 'shorter',
    'Fix it now.': 'fix_now',
    'Decline it.': 'decline',
}


def parse_time(s):
    try:
        return datetime.fromisoformat(s.replace('Z', '+00:00'))
    except (AttributeError, ValueError):
        return None


def words(s):
    return len(re.findall(r'\S+', s or ''))


def cut(s, n=140):
    s = re.sub(r'\s+', ' ', s or '').strip()
    return s if len(s) <= n else s[: n - 1] + '…'


def follow_up(body):
    """The button a user message came from, else 'own' for their own words."""
    first = (body or '').strip().split('\n', 1)[0].strip()
    return BUTTONS.get(first, 'own')


def finding_body(t):
    """The comment as Claude wrote it: the answer, or once posted, the first
    message that is not a follow-up."""
    a = t.get('answer')
    if a and a.get('author') == 'agent':
        return a.get('body', '')
    for m in t.get('messages', []):
        if m.get('author') in ('agent', 'user') and follow_up(m.get('body')) == 'own':
            return m.get('body', '')
    return a.get('body', '') if a else ''


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--days', type=int, default=30)
    ap.add_argument('--deck')
    args = ap.parse_args()
    root = os.path.join(deck_home(args.deck), 'state', 'reviews')
    since = datetime.now(timezone.utc) - timedelta(days=args.days)

    per = defaultdict(lambda: {'n': 0, 'accept': 0, 'reject': 0, 'undecided': 0, 'words': [], 'asked': Counter(), 'threadsAsked': 0})
    rejected, asked_on, sessions, reviews = [], [], [], 0
    for path in sorted(glob.glob(os.path.join(root, '*', '*.json'))):
        try:
            r = json.load(open(path))
        except (OSError, ValueError):
            continue
        key = f"{r.get('project')}/{r.get('id')}"
        if (s := r.get('lastSession')) and (parse_time(s.get('at')) or since) >= since:
            sessions.append({k: s.get(k) for k in ('kind', 'at', 'hunted', 'findings', 'error', 'seconds', 'costUsd')} | {'review': key})
        mine = [t for t in r.get('threads', []) if t.get('authorType') == 'agent' and (parse_time(t.get('createdAt')) or since) >= since]
        if mine:
            reviews += 1
        for t in mine:
            sev = t.get('severity') or 'none'
            p = per[sev]
            p['n'] += 1
            d = t.get('decision')
            p['accept' if d == 'accept' else 'reject' if d == 'reject' else 'undecided'] += 1
            body = finding_body(t)
            p['words'].append(words(body))
            # A user message on the forge (remoteId) is a posted comment, not a question to Claude.
            asks = [follow_up(m.get('body')) for m in t.get('messages', []) if m.get('author') == 'user' and not m.get('remoteId') and m.get('body') != body]
            asks = [a for a in asks if a not in ('fix_now', 'decline')]
            p['asked'].update(asks)
            if asks:
                p['threadsAsked'] += 1
                asked_on.append({'review': key, 'thread': t.get('id'), 'severity': sev, 'asked': asks, 'comment': cut(body)})
            if d == 'reject':
                rejected.append({'review': key, 'thread': t.get('id'), 'severity': sev, 'comment': cut(body)})

    total = sum(p['n'] for p in per.values())
    out = {
        'days': args.days,
        'reviews': reviews,
        'findings': total,
        'perSeverity': {
            sev: {
                'n': p['n'],
                'accept': p['accept'],
                'reject': p['reject'],
                'undecided': p['undecided'],
                'rejectRate': round(p['reject'] / p['n'], 2),
                'wordsP50': statistics.median(p['words']) if p['words'] else 0,
                'wordsMax': max(p['words'], default=0),
                'followUpRate': round(p['threadsAsked'] / p['n'], 2),
                'followUps': dict(p['asked']),
            }
            for sev, p in sorted(per.items(), key=lambda kv: -kv[1]['n'])
        },
        'sessions': {
            'n': len(sessions),
            'failed': [s for s in sessions if s.get('error')],
            'noFindings': [s['review'] for s in sessions if s.get('hunted') and not s.get('findings')],
        },
        'rejected': rejected[:15],
        'askedOn': asked_on[:15],
    }
    json.dump(out, sys.stdout, indent=1, ensure_ascii=False)
    print()


if __name__ == '__main__':
    main()
