#!/usr/bin/env python3
"""يفشل لو أي ختم (sha256) اتغير من غير بلوك rotation موثّق.

الاستخدام: registry_check.py <النسخة القديمة> <النسخة الجديدة>
rotation المطلوب: {"date": "...", "approved_by": "...", "reason": "..."}
"""
import json, sys

def main(old_path, new_path):
    old = json.load(open(old_path, encoding='utf-8'))
    new = json.load(open(new_path, encoding='utf-8'))
    bad, added, ok = [], [], []
    for pkg, e in new.get('apps', {}).items():
        o = old.get('apps', {}).get(pkg)
        if not o:
            added.append(pkg)
            continue
        if o.get('sha256') != e.get('sha256'):
            rot = e.get('rotation') or {}
            if rot.get('approved_by') and rot.get('date') and rot.get('reason'):
                ok.append('%s → %s (rotation: %s)' % (pkg, e.get('sha256', '')[:12], rot.get('approved_by')))
            else:
                bad.append('%s: %s → %s' % (pkg, o.get('sha256', '')[:12], e.get('sha256', '')[:12]))
    for a in added:
        print('تطبيق جديد: %s' % a)
    for k in ok:
        print('تغيير ختم موثّق: %s' % k)
    if bad:
        print('::error::ختم اتغير من غير rotation موثّق: %s' % ' · '.join(bad))
        print('لو التغيير مقصود: ضيف في المدخل "rotation": {"date":"YYYY-MM-DD","approved_by":"<مين وافق>","reason":"<ليه>"}')
        return 1
    print('مفيش تغيير ختم غير موثّق')
    return 0

if __name__ == '__main__':
    sys.exit(main(sys.argv[1], sys.argv[2]))
