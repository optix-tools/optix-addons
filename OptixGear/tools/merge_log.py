#!/usr/bin/env python3
"""Merge recorded OptixGearLog files (WTF/Account/<name>/SavedVariables/OptixGear.lua)
into Data/Recorded.lua, the notes Gear Inspector ships with.
    python3 tools/merge_log.py <addon dir> <OptixGear.lua> [more ...]"""
import sys, lupa
root, files = sys.argv[1], sys.argv[2:]
L = lupa.LuaRuntime(unpack_returned_tuples=True)
def tbl(t):
    if lupa.lua_type(t) != 'table': return t
    return {k: tbl(v) for k, v in t.items()}
out = {'vendor': {}, 'quest': {}, 'drop': {}, 'kills': {}}
# start from what's already shipped
ship = L.execute(open(f'{root}/Data/Recorded.lua').read().replace('local ADDON, ns = ...', 'local ns = {}') + '\nreturn ns.DATA.recorded')
base = [tbl(ship)]
for f in files:
    env = L.eval('function(src) local e = {} ; load(src, "sv", "t", e)() ; return e.OptixGearLog end')
    base.append(tbl(env(open(f, encoding='utf-8', errors='replace').read())) or {})
for log in base:
    for kind in ('vendor', 'quest'):
        for iid, srcs in (log.get(kind) or {}).items():
            for sid, v in srcs.items():
                cur = out[kind].setdefault(int(iid), {}).get(int(sid))
                if not cur or (v.get('t') or 0) >= (cur.get('t') or 0):
                    out[kind][int(iid)][int(sid)] = {k: v[k] for k in ('n', 'z', 'c', 'f') if v.get(k) is not None}
    for iid, srcs in (log.get('drop') or {}).items():
        for key, n in srcs.items():
            d = out['drop'].setdefault(int(iid), {}); d[str(key)] = d.get(str(key), 0) + int(n)
    for key, K in (log.get('kills') or {}).items():
        cur = out['kills'].setdefault(str(key), {'k': 0})
        cur['k'] += int(K.get('k') or 0)
        for f in ('n', 'z', 'i'):
            if K.get(f): cur[f] = K[f]
def lua(v):
    if isinstance(v, dict):
        parts = []
        for k in sorted(v, key=lambda x: (isinstance(x, str), x)):
            key = f'[{k}]' if isinstance(k, int) else (f'["{k}"]' if not k.isidentifier() else k)
            parts.append(f'{key}={lua(v[k])}')
        return '{' + ','.join(parts) + '}'
    if isinstance(v, str): return '"' + v.replace('\\', '\\\\').replace('"', '\\"') + '"'
    return str(v)
# shipped notes keep only counts and names, never timestamps
with open(f'{root}/Data/Recorded.lua', 'w') as fh:
    fh.write('-- Where gear comes from, as recorded in play (vendors, quest rewards, drops with how many\n'
             '-- were looted): merged from players\' OptixGearLog by tools/merge_log.py before each release.\n'
             'local ADDON, ns = ...\nns.DATA = ns.DATA or {}\nns.DATA.recorded = {\n')
    for kind in ('vendor', 'quest', 'drop', 'kills'):
        fh.write(f'{kind} = {{\n')
        for k in sorted(out[kind], key=str):
            key = f'[{k}]' if isinstance(k, int) else f'["{k}"]'
            fh.write(f'{key}={lua(out[kind][k])},\n')
        fh.write('},\n')
    fh.write('}\n')
print({k: len(v) for k, v in out.items()})
