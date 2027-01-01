import pathlib, collections
root=pathlib.Path('apps/admin_flutter/build/web')
counts=collections.Counter()
maps=[]
for p in root.rglob('*'):
    assert not p.is_symlink(), 'unexpected symlink in build'
    if not p.is_file():continue
    ext=p.suffix.lower()
    if ext in ('.map','.pem','.key','.p12','.pfx'):
        counts[ext]+=1
    if ext=='.map':maps.append(p)
print('Generated forbidden-type counts:',dict(counts))
assert not any(counts[x] for x in ('.pem','.key','.p12','.pfx')), 'non-map forbidden file present'
for p in maps:p.unlink()
print('Stripped source-map count:',len(maps))
