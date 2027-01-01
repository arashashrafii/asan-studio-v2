import hashlib, io, os, pathlib, re, stat, zipfile, zlib
root = pathlib.Path('apps/admin_flutter/build/web')
assert (root / 'index.html').is_file()
assert (root / 'main.dart.js').is_file()
for p in (pathlib.Path('apps/admin_flutter/assets/sample'),
          pathlib.Path('apps/admin_flutter/assets/sample_media'),
          pathlib.Path('apps/site/public/media')):
    assert not p.exists() or not any(x.is_file() or x.is_symlink() for x in p.rglob('*')), 'nonpublic source staged'
# Derive legacy private sample filename(s) from existing public source;
# keep private identifiers out of this workflow and its logs.
forbidden = set()
for p in pathlib.Path('apps/admin_flutter/lib').rglob('*.dart'):
    data = p.read_bytes()
    for m in re.finditer(rb'assets/sample/([A-Za-z0-9_]+\.json)', data):
        name = m.group(1).lower()
        stem = name.removesuffix(b'.json')
        forbidden.update([name, stem, stem.replace(b'_',b''), stem.replace(b'_',b' '), stem.replace(b'_',b'-')])
assert forbidden, 'private marker inventory unavailable'
secrets = [
    re.compile(rb'(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|AIza[A-Za-z0-9_-]{35,}|(?:AKIA|ASIA)[A-Z0-9]{16}|xox[baprs]-[A-Za-z0-9-]{15,})'),
    re.compile(rb'-----BEGIN(?: [A-Z0-9]+)* PRIVATE KEY(?: BLOCK)?-----'),
    re.compile(rb'(?i)(?:cloudflare_api_token|github_token|openai_api_key|aws_secret_access_key|client_secret|access_token)\s*[:=]\s*["\']?[A-Za-z0-9_+/-]{24,}'),
]
# Exact false matches independently reproduced from the locked public
# Go engine's WASM data section. No raw matched bytes are retained.
# Standalone candidate tokens always fail; other larger substrings,
# text, unknown binary names and changed fingerprints fail closed.
known_public_go_substrings = {
    '08e6dcb0817069b3a108dca4ad957ee2e2777547bc715a23208400be664992ce',
    '51ed102459db30f1cbbe617013efa6de2a840f4637b7b97e973576a0bda48412',
    '616aaeb84ddad47d2440da2f66df93f94b49d2554cb7f6b3133f3fb079f2f724',
    '7824e7cd00e1512ed8d3de1766a6e4c22a341e3eb69891c8b27c9132324def12',
    '7e35ca706ea9400c43a4901105153470941e8bace5f233d749b18377b2130b46',
    '950f57a8509450404469c97eb54157d1dd9d4aa39da5c269dd369780bcf4f172',
    'c706031c235829cdd153277267e7c1dae03091c7d07b616352e3a733b834335c',
}
sk_broad=re.compile(rb'sk-[A-Za-z0-9_-]{32,}')
sk_standalone=re.compile(rb'(?<![A-Za-z0-9_-])sk-[A-Za-z0-9_-]{32,}(?![A-Za-z0-9_-])')
def check_sk(name,data):
    assert not sk_standalone.search(data),'standalone credential pattern in output'
    hits=list(sk_broad.finditer(data))
    if not hits:return
    assert pathlib.PurePosixPath(name).name=='engine.wasm' and data[:8]==b'\x00asm\x01\x00\x00\x00','unknown sk-prefix substring in output'
    def read_leb(pos):
        val=0
        for shift in range(0,35,7):
            assert pos<len(data),'truncated WASM section'
            x=data[pos];pos+=1;val|=(x&127)<<shift
            if not x&128:return val,pos
        raise AssertionError('invalid WASM section length')
    pos=8;section_bounds=[]
    while pos<len(data):
        kind=data[pos];size,start=read_leb(pos+1);end=start+size
        assert end<=len(data),'invalid WASM section bound'
        section_bounds.append((kind,start,end));pos=end
    observed=set()
    for m in hits:
        digest=hashlib.sha256(m.group()).hexdigest()
        assert m.start()>0 and re.match(rb'[A-Za-z0-9]',data[m.start()-1:m.start()]) and digest in known_public_go_substrings and any(k==11 and a<=m.start()<m.end()<=z for k,a,z in section_bounds),'unrecognized sk-prefix substring'
        observed.add(digest)
    assert len(hits)==len(observed)==len(known_public_go_substrings) and observed==known_public_go_substrings,'public Go substring fingerprint set changed'
max_total=600*1024*1024
max_entry=150*1024*1024
max_items=20000
aggregate=0
items=0
def pathcheck(name):
    low=name.lower()
    pieces=name.rstrip('/').split('/')
    assert name and not name.startswith('/') and '\\' not in name and '\x00' not in name and not re.match(r'^[a-z]:',low), 'unsafe archive path'
    assert not any(x in ('..','.','') for x in pieces), 'unsafe archive traversal'
    assert not re.search(r'(^|/)(?:\.env[^/]*(?:/|$)|sample_media(?:/|$)|sample(?:/|$)|\.git(?:/|$))',low), 'nonpublic asset path'
    assert not low.endswith(('.map','.pem','.key','.p12','.pfx')), 'disallowed file type'
    assert not any(needle in low.encode() for needle in forbidden), 'private filename in output path'
def scan(name,data,depth=0):
    global aggregate,items
    pathcheck(name)
    items += 1;aggregate += len(data)
    assert items <= max_items and aggregate <= max_total and len(data) <= max_entry and depth <= 4, 'archive inspection limits exceeded'
    lower=data.lower()
    assert not any(needle in lower for needle in forbidden), 'private filename literal remained in output'
    assert not any(pattern.search(data) for pattern in secrets), 'credential pattern in output'
    check_sk(name,data)
    low=name.lower()
    iszip=data.startswith((b'PK\x03\x04',b'PK\x05\x06',b'PK\x07\x08')) or low.endswith('.zip')
    isgzip=data.startswith(b'\x1f\x8b') or low.endswith(('.gz','.tgz'))
    if iszip:
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            names=set()
            assert len(z.infolist())<=max_items-items, 'ZIP member count exceeds bound'
            for member in z.infolist():
                pathcheck(member.orig_filename)
                membername=member.filename
                assert membername.casefold() not in names, 'duplicate ZIP paths'
                names.add(membername.casefold())
                typ=stat.S_IFMT(member.external_attr >> 16)
                assert typ in (0,stat.S_IFREG,stat.S_IFDIR) and not (member.flag_bits&1), 'unsafe or encrypted ZIP member'
                assert member.compress_type in (zipfile.ZIP_STORED,zipfile.ZIP_DEFLATED), 'unsupported ZIP compression'
                if member.is_dir():
                    items += 1
                    assert items<=max_items, 'ZIP directory count exceeds bound'
                    continue
                assert member.file_size <= max_entry and aggregate+member.file_size<=max_total, 'ZIP expansion exceeds bound'
                with z.open(member) as stream:
                    payload=stream.read(max_entry+1)
                assert len(payload)==member.file_size, 'bad ZIP member size'
                scan(membername,payload,depth+1)
    elif isgzip:
        remaining=data
        expanded=name[:-3] if low.endswith('.gz') else name+'.expanded'
        while remaining:
            assert remaining.startswith(b'\x1f\x8b\x08') and len(remaining)>=18, 'bad gzip header'
            flags=remaining[3];assert not flags&0xe0,'unsupported gzip flags'
            pos=10
            if flags&4:
                assert len(remaining)>=pos+2,'bad gzip extra header'
                extra=int.from_bytes(remaining[pos:pos+2],'little')
                pos+=2+extra
            membername=expanded
            if flags&8:
                end=remaining.find(b'\x00',pos,min(len(remaining),pos+4096))
                assert end>=pos,'bad gzip member name'
                membername=remaining[pos:end].decode('latin1')
                pathcheck(membername)
                pos=end+1
            if flags&16:
                end=remaining.find(b'\x00',pos,min(len(remaining),pos+4096))
                assert end>=pos,'bad gzip comment'
                pos=end+1
            if flags&2:pos+=2
            assert pos<len(remaining),'truncated gzip header'
            decoder=zlib.decompressobj(wbits=31)
            payload=decoder.decompress(remaining,max_entry+1)
            assert decoder.eof and len(payload)<=max_entry and not decoder.unconsumed_tail,'gzip expansion exceeds bound or malformed'
            next_member=decoder.unused_data
            assert len(next_member)<len(remaining),'gzip member did not advance'
            scan(membername,payload,depth+1)
            remaining=next_member
    else:
        assert not low.endswith(('.tar','.bz2','.xz','.7z','.rar','.zst','.br')) and not data.startswith((b'BZh',b'\xfd7zXZ\x00',b'7z\xbc\xaf\x27\x1c',b'Rar!\x1a\x07',b'\x28\xb5\x2f\xfd')) and data[257:262]!=b'ustar', 'unexpected archive compression'
manifest=[]
total=0
for p in sorted(root.rglob('*')):
    assert not p.is_symlink(), 'symlinks are not permitted'
    if not p.is_file(): continue
    rel=p.relative_to(root).as_posix()
    assert p.stat().st_size<=max_entry, 'file exceeds inspection bound'
    data=p.read_bytes();total+=len(data)
    scan(rel,data)
    manifest.append(hashlib.sha256(data).hexdigest()+'  '+rel)
assert total <= 300*1024*1024, 'uncompressed output too large'
out=pathlib.Path('artifact-meta');out.mkdir()
(out/'SHA256SUMS.txt').write_text('\n'.join(manifest)+'\n')
(out/'COMMIT.txt').write_text(os.environ['EXPECTED_SHA']+'\n')
