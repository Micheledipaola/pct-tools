# check(S, EN): what is wrong in the strings S of a translation, against the
# English ones: a list of lines, empty if all is well. gst.py calls it.
import re

# (the Save dialog cuts a prompt after 26 characters or so)
LONGEST = {'p_new': 26, 'p_big': 26, 'p_share': 26, 'p_cvout': 26,
           'f_new': 13, 'f_big': 13, 'f_folder': 15, 'x_field': 18, 'x_boot': 255}


def alert_parts(s):
    """'72|text|^#0' -> size and icon, the *0, *1... in it, the buttons"""
    p = s[3:].split(s[2])
    return s[:2], sorted(set(re.findall(r'\*\d', p[0]))), p[1:]


def check(S, EN):
    bad = ['%s: missing' % k for k in EN if k not in S]
    bad += ['%s: not a string of the Tools' % k for k in S if k not in EN]
    for k, en in EN.items():
        if k not in S:
            continue
        s = S[k]
        if type(s) != type(en):
            bad.append('%s: a %s in English' % (k, type(en).__name__))
            continue
        if isinstance(en, list):
            if len(s) != len(en):
                bad.append('%s: %d lines, not %d' % (k, len(s), len(en)))
            continue
        if k.startswith('a_'):
            if len(s) < 4 or not re.match(r'\d[0-4]\W', s):
                bad.append('%s: must start like the English: %r' % (k, en[:3]))
                continue
            (_, subs, buttons), (_, ensubs, enbuttons) = alert_parts(s), alert_parts(en)
            if subs != ensubs:
                bad.append('%s: has %s, the English %s' % (k, ' '.join(subs) or 'no *0', ' '.join(ensubs) or 'none'))
            if len(buttons) != len(enbuttons):
                bad.append('%s: %d buttons, not %d' % (k, len(buttons), len(enbuttons)))
            elif [b[:1] == '^' for b in buttons] != [b[:1] == '^' for b in enbuttons]:
                bad.append('%s: ^ (the default button) must be where the English has it' % k)
        if len(s) > LONGEST.get(k, 1 << 16):
            bad.append('%s: %d characters, %d at most' % (k, len(s), LONGEST[k]))
        if k.startswith('f_') and not re.fullmatch(r'[A-Za-z][A-Za-z0-9.]*', s):
            bad.append('%s: a ProDOS name has letters, digits and full stops only' % k)
        if k.startswith('x_') and not s.isascii():
            bad.append('%s: no accents here' % k)
    return bad
