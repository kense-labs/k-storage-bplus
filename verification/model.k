import std;
import storage_bplus from "..";
fn law(index: i64, expected: bool, actual: bool, post: bool) {
    print(index, " ", if expected { 1 } else { 0 }, " ", if actual { 1 } else { 0 }, " ", if post { 1 } else { 0 });
}
fn main() {
    let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"]; var k = 0;
    for n in 2..11 { for large in 5 { for mode in 3 {
        var rows: storage_bplus::Entry[>..] = [];
        for i in n { rows.push(storage_bplus::Entry { names[i], if i == large { "long-value" } else { "" } }); }
        if mode == 1 { rows[1].key = "a"; } if mode == 2 { rows[0].key = ""; }
        var out = storage_bplus::Split { left: -1, separator: "prior" }; let rc = storage_bplus::split_node(rows, out);
        let want = n >= 4 && mode == 0; var score = 10000; var best = -1;
        if want { for m in 2..n - 1 { let a = m * 17 + (if large < m { 10 } else { 0 }); let b = (n - m) * 17 + (if large >= m && large < n { 10 } else { 0 });
            let diff = if a > b { a - b } else { b - a }; if diff < score { score = diff; best = m; } } }
        law(k, want, rc == 0, if want { out.left == best && out.separator[..] == names[best] } else { out.left == -1 && out.separator[..] == "prior" }); k += 1;
    } } }
    page_cases();
    offline_cases();
}

fn page_cases() {
    let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p"];
    var index = 135;
    for size in [5, 6, 7, 8, 9, 10, 12, 16] {
        var items: storage_bplus::Entry[>..] = [];
        for j in size { items.push(storage_bplus::Entry { names[j], "v" }); }
        var raw = str(""); assert(storage_bplus::build(items, 4, raw) == 0);
        let root = 16384;
        let split = root + 16 + 16 * storage_bplus::get(raw, root + 10, 2);
        for flags in 64 {
            var bytes = str(raw[..raw.len - 32]);
            if (flags & 1) != 0 { bytes[split] = 'A'; }
            if (flags & 2) != 0 { bytes[root + 24] = 4; }
            if (flags & 4) != 0 { bytes[root + 40] = bytes[root + 24]; }
            if (flags & 8) != 0 { bytes[20480 + 20] ^= 1; }
            if (flags & 16) != 0 { bytes[20480 + 15] = 1; }
            if (flags & 32) != 0 { bytes[4096 + 72] ^= 1; }
            var rows: storage_bplus::Record[>..] = [];
            rows.push(storage_bplus::Record { 1, 2, 3, false });
            var meta = storage_bplus::Image { tx: 77, .. };
            let rc = storage_bplus::scan_pages(bytes, "key", rows, meta);
            let expected = flags == 0;
            var post = rc == 4 && rows.len == 1 && rows[0].key == 1 && rows[0].end == 3 && meta.tx == 77;
            if expected {
                post = rows.len == size && meta.size == 4096 && meta.tx == 3 && meta.pages * 4096 == bytes.len;
                for j in rows.len {
                    let row = rows[j];
                    if j >= size || row.bucket || bytes[row.key..row.value] != names[j] || bytes[row.value..row.end] != "v" { post = false; }
                }
            }
            law(index, expected, rc == 0, post); index += 1;
        }
    }
    var keys:   u8[1][128]                = [[0]; 128];
    var source: storage_bplus::Entry[>..] = [];
    for i in 128 {
        keys[i][0] = i as u8;
        source.push(storage_bplus::Entry { keys[i][..], "ok" });
    }
    for fanout in [4, 5, 16, 32] { for n in 129 {
        var raw = str("");
        var rows: storage_bplus::Record[>..] = [];
        var info = storage_bplus::Image { .. };
        let ok = storage_bplus::build(source[..n], fanout, raw) == 0 && storage_bplus::scan_bucket(raw, "key", rows, info) == 0;
        var post = rows.len == n;
        for i in rows.len {
            let r = rows[i];
            if r.value != r.key + 1 || raw[r.key] != i || raw[r.value..r.end] != "ok" { post = false; }
        }
        law(index, true, ok, post); index += 1;
    } }

    var base = str(""); assert(storage_bplus::build(source[..1], 4, base) == 0);
    let ids = [0, 1, 2, 3, 9, 10, 11, 12];
    for first in ids { for second in ids { for flags in 4 {
        var bytes = str(base[..base.len - 32]);
        for slot in 2 {
            let at = slot * 4096;
            storage_bplus::put(bytes, at + 64, 8, if slot == 0 { first } else { second });
            if (flags & 2) != 0 && slot == 0 { storage_bplus::put(bytes, at + 32, 8, bytes.len / 4096); }
            var h: u64 = 14695981039346656037;
            for c in bytes[at + 16..at + 72] { h ^= c; h *= 1099511628211; }
            for i in 8 { bytes[at + 72 + i] = (h >> (8 * i)) as! u8; }
        }
        if (flags & 1) != 0 { bytes[4096 + 72] ^= 1; }
        var info = storage_bplus::Image { tx: 77, .. };
        let ok = storage_bplus::snapshot_meta(bytes, info);
        let want = flags == 0 && (first + 1 == second || second + 1 == first);
        let newest = if first > second { first } else { second };
        law(index, want, ok, info.tx == (if want { newest } else { 77 })); index += 1;
    } } }
    replay_cases(index);
    prepare_cases();
    lease_cases();
}
fn reference_crc(bytes: const u8[:]) -> u32 {
    var state: u32 = 0xffffffff;
    for b in bytes {
        state ^= b;
        for i in 8 { if (state & 1) == 1 { state = (state >> 1) ^ 0x82f63b78; } else { state >>= 1; } }
    }
    return state ^ 0xffffffff;
}
fn replay_cases(start: i64) {
    assert(reference_crc("123456789") == 0xe3069283);
    for code in 256 {
        var keys: u8[..18][4] = [""; 4]; var values: u8[..16][4] = [""; 4];
        var first = [0, 0]; var last = [0, 0]; var versions = [0, 0];
        var entries: storage_bplus::Entry[>..] = [];
        var stream = str("key");
        for j in 4 {
            let op = (code >> (2 * j)) & 3; let id = op & 1; let rev = j + 2;
            keys[j].append("\0\0\0\0\0\0\0"); keys[j].push(rev as u8); keys[j].append("_\0\0\0\0\0\0\0\0");
            values[j].append("\x0a\x01"); values[j].push((97 + id) as u8);
            if op >= 2 {
                keys[j].push(116); first[id] = 0; last[id] = 0; versions[id] = 0;
            } else {
                if first[id] == 0 { first[id] = rev; }
                last[id] = rev; versions[id] += 1;
                values[j].push(16); values[j].push(first[id] as u8); values[j].push(24); values[j].push(rev as u8);
                values[j].push(32); values[j].push(versions[id] as u8); values[j].append("\x2a\x01"); values[j].push(rev as u8);
                values[j].append("\x30\x07");
            }
            stream.append(keys[j]); stream.append(values[j]);
        }
        for j in 4 { entries.push(storage_bplus::Entry { keys[j][..], values[j][..] }); }
        var data = str(""); assert(storage_bplus::build(entries, 4, data) == 0);
        var rows: storage_bplus::Live[>..] = [];
        var info = storage_bplus::Status { .. };
        let rc = storage_bplus::recover_etcd(data, rows, info);
        var ok = info.bytes == data.len - 32 && info.revision == 5 && info.count == rows.len && info.checksum == reference_crc(stream);
        var n = 0;
        for id in 2 {
            if last[id] == 0 { continue; }
            if n >= rows.len { ok = false; break; }
            let r = rows[n]; n += 1;
            if r.stop != r.key + 1 || data[r.key] != 97 + id || r.created != first[id] || r.modified != last[id] || r.version != versions[id] || r.lease != 7 || r.end != r.value + 1 || data[r.value] != last[id] { ok = false; }
        }
        law(start + code, true, rc == 0, ok && n == rows.len);
    }
    let one = [storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0", "\x0a\x01a\x10\x02\x18\x02\x20\x01" }];
    var base = str(""); assert(storage_bplus::build(one, 4, base) == 0);
    for flags in 256 {
        var data = str(base[..base.len - 32]);
        let free = 8192; let key = 16384 + 32; let val = key + 17;
        if (flags & 1) != 0 { data[free + 10] = 1; data[free + 16] = 4; }
        if (flags & 2) != 0 { data[free + 8] = 2; }
        if (flags & 4) != 0 { data[free + 12] = 9; }
        if (flags & 8) != 0 { data[key + 8] = 0; }
        if (flags & 16) != 0 { data[val + 1] = 250; }
        if (flags & 32) != 0 { data[val + 6] = 3; }
        if (flags & 64) != 0 { data[val + 8] = 128; }
        let digest = storage_bplus::snapshot_digest(data); data.append(digest);
        if (flags & 128) != 0 { data[data.len - 1] ^= 1; }
        var rows: storage_bplus::Live[>..] = []; rows.push(storage_bplus::Live { version: 99, .. });
        var info = storage_bplus::Status { revision: 77, .. };
        let rc = storage_bplus::recover_etcd(data, rows, info);
        let post = if flags == 0 { info.revision == 2 && rows.len == 1 && rows[0].version == 1 } else { rc == 4 && info.revision == 77 && rows.len == 1 && rows[0].version == 99 };
        law(start + 256 + flags, flags == 0, rc == 0, post);
    }
}
fn sample_db(bits: i64) -> u8[>..] {
    let member = "{\"id\":1,\"peerURLs\":[\"http://127.0.0.1:1\"],\"name\":\"t\"}";
    let full = "{\"id\":1,\"peerURLs\":[\"http://127.0.0.1:1\"],\"name\":\"t\",\"clientURLs\":[\"http://127.0.0.1:2\"]}";
    let pages = [storage_bplus::Entry { "key", "\x04\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" },
          storage_bplus::Entry { "members", "\x05\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" },
          storage_bplus::Entry { "members_removed", "\x06\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" },
          storage_bplus::Entry { "meta", "\x07\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" }];

    var raw = str("");
    for i in 2 { storage_bplus::allocate(raw, i, 4, 0, 4096); storage_bplus::meta(raw[i * 4096..], i, 8); }
    storage_bplus::allocate(raw, 2, 16, 0, 4096);
    storage_bplus::leaf(raw, pages);
    for j in 4 { raw[3 * 4096 + 16 + j * 16] = 1; }
    let kv = [storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0", "\x0a\x01a\x10\x02\x18\x02\x20\x01" }];
    storage_bplus::leaf(raw, kv);
    let members = [storage_bplus::Entry { if (bits & 1) == 0 { "1" } else { "2" }, if (bits & 2) == 0 { full } else { member } }];
    storage_bplus::leaf(raw, members);
    storage_bplus::leaf(raw, members[..(bits >> 2) & 1]);
    let meta = [storage_bplus::Entry { "confState", if (bits & 8) == 0 { "{\"voters\":[1],\"auto_leave\":false}" } else { "{}" } },
          storage_bplus::Entry { "consistent_index", if (bits & 16) == 0 { "\x01\x02\x03\x04\x05\x06\x07\x08" } else { "bad" } },
          storage_bplus::Entry { "term", "\x08\x07\x06\x05\x04\x03\x02\x01" }];
    storage_bplus::leaf(raw, meta[..(if (bits & 32) == 0 { 3 } else { 2 })]);
    let digest = storage_bplus::snapshot_digest(raw); raw.append(digest);
    if (bits & 64) != 0 { raw[raw.len - 1] ^= 1; }
    return raw;
}
fn prepare_cases() {
    let member = "{\"id\":1,\"peerURLs\":[\"http://127.0.0.1:1\"],\"name\":\"t\"}";
    for bits in 256 {
        let raw = sample_db(bits);
        var db = str("prior"); var status = storage_bplus::Status { revision: 99, .. };
        let rc = storage_bplus::prepare_single(raw, if (bits & 128) == 0 { "1" } else { "01" }, member, db, status);
        let want = bits == 0 || bits == 2;
        var post = db[..] == "prior" && status.revision == 99;
        if want && rc == 0 {
            var r: storage_bplus::Record[>..] = []; var image = storage_bplus::Image { .. };
            post = status.revision == 2 && status.count == 1 && db.len == 32768 && db[16384..20480] == raw[16384..20480];
            post = post && storage_bplus::scan_pages(db, "members", r, image) == 0 && r.len == 1 && db[r[0].value..r[0].end] == member;
            post = post && storage_bplus::scan_pages(db, "meta", r, image) == 0 && r.len == 3;
            for x in r { if db[x.key..x.value] != "confState" && db[x.value..x.end] != "\0\0\0\0\0\0\0\x01" { post = false; } }
        }
        law(1931 + bits, want, rc == 0, post);
    }
    group_cases();
}
fn group_cases() {
    let a = storage_bplus::Entry { "f", "{\"id\":15,\"peerURLs\":[\"http://127.0.0.1:1\"],\"name\":\"a\"}" };
    let b = storage_bplus::Entry { "10", "{\"id\":16,\"peerURLs\":[\"http://127.0.0.1:2\"],\"name\":\"b\"}" };
    let c = storage_bplus::Entry { "ff", "{\"id\":255,\"peerURLs\":[\"http://127.0.0.1:3\"],\"name\":\"c\"}" };
    for bits in 256 {
        var members = [a, b, c];
        if (bits & 1) != 0 { members[1] = a; }
        if (bits & 2) != 0 { members[0].key = "0f"; }
        if (bits & 4) != 0 { members[2].value = b.value; }
        let n = if (bits & 8) != 0 { 0 } else { 3 };
        let raw = sample_db((bits & 112) | ((bits >> 5) & 4));
        var db = str("prior"); var info = storage_bplus::Status { revision: 99, .. };
        let rc = storage_bplus::prepare_group(raw, members[..n], db, info);
        let want = bits == 0 || bits == 128;
        var post = db[..] == "prior" && info.revision == 99;
        if want && rc == 0 {
            var r: storage_bplus::Record[>..] = []; var image = storage_bplus::Image { .. };
            post = info.revision == 2 && info.count == 1 && storage_bplus::scan_pages(db, "members", r, image) == 0 && r.len == 3;
            let ordered = [b, a, c];
            for i in 3 { post = post && db[r[i].key..r[i].value] == ordered[i].key && db[r[i].value..r[i].end] == ordered[i].value; }
            post = post && storage_bplus::scan_pages(db, "members_removed", r, image) == 0 && r.len == 0;
            post = post && storage_bplus::scan_pages(db, "meta", r, image) == 0 && r.len == 3;
            let expected = ["{\"voters\":[15,16,255],\"auto_leave\":false}", "\0\0\0\0\0\0\0\x03", "\0\0\0\0\0\0\0\x01"];
            for i in 3 { post = post && db[r[i].value..r[i].end] == expected[i]; }
            post = post && db[16384..20480] == raw[16384..20480];
        }
        law(2187 + bits, want, rc == 0, post);
    }
    var index = 2443;
    var payload = str(""); for i in 8193 { payload.push(i as! u8); }
    var keys: u8[1][33] = [[0]; 33];
    for i in 33 { keys[i][0] = i as u8; }
    for size in [0, 1, 2023, 2024, 2025, 4062, 4063, 4064, 4096, 8193] {
        var source: storage_bplus::Entry[>..] = [];
        for i in 33 { source.push(storage_bplus::Entry { keys[i][..], payload[..size] }); }
        for n in [0, 1, 2, 3, 4, 5, 8, 10, 12, 16, 17, 32, 33] {
            var data = str(""); assert(storage_bplus::build(source[..0], 4, data) == 0);
            var pages = str(data[..16384]);
            let ok = storage_bplus::compact_bucket(pages, source[..n]);
            for i in 2 { storage_bplus::meta(pages[i * 4096..], i, pages.len / 4096); }
            var rows: storage_bplus::Record[>..] = []; var info = storage_bplus::Image { .. };
            var post = storage_bplus::scan_pages(pages, "key", rows, info) == 0 && rows.len == n;
            for i in rows.len {
                let r = rows[i]; post = post && pages[r.key] == i && pages[r.value..r.end] == payload[..size];
            }
            law(index, true, ok, post); index += 1;
        }
    }
}
fn lease_cases() {
    var index = 2573;
    for ttl in [0, 1, 2, 127] { for remain in [0, 1, 2, 127] { for flags in 32 {
        var key = str("\0\0\0\0\0\0\0\x01");
        var msg = str("\x08\x01\x10"); msg.push(ttl as u8);
        if remain != 0 { msg.push(24); msg.push(remain as u8); }
        if (flags & 1) != 0 { key.pop(); }
        if (flags & 2) != 0 { msg[1] = 3; }
        if (flags & 4) != 0 { msg.append("\x10\x01"); }
        if (flags & 8) != 0 { msg.push(128); }
        if (flags & 16) != 0 { key[0] = 128; }
        var g = storage_bplus::Grant { id: 99, ttl: 77, attached: 42, .. };
        let ok = storage_bplus::decode_grant(key, msg, g);
        let want = flags == 0 && ttl > 0 && remain <= ttl;
        let post = if want { g.id == 1 && g.ttl == ttl && g.remaining == remain && g.attached == 0 } else { g.id == 99 && g.ttl == 77 && g.attached == 42 };
        law(index, want, ok, post); index += 1;
    } } }
    let names = [storage_bplus::Entry { "key", "\x04\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" },
          storage_bplus::Entry { "lease", "\x05\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" }];
    let table = [storage_bplus::Entry { "\0\0\0\0\0\0\0\x01", "\x08\x01\x10\x08" },
          storage_bplus::Entry { "\0\0\0\0\0\0\0\x03", "\x08\x03\x10\x09\x18\x02" }];
    for which in 4 { for a in 5 { for b in 5 {
        var raw = str("");
        for i in 2 { storage_bplus::allocate(raw, i, 4, 0, 4096); storage_bplus::meta(raw[i * 4096..], i, 6); }
        storage_bplus::allocate(raw, 2, 16, 0, 4096); storage_bplus::leaf(raw, names);
        raw[12304] = 1; raw[12320] = 1;
        var av = str("\x0a\x01a\x10\x02\x18\x03\x20\x02"); if a != 0 { av.push(48); av.push(a as u8); }
        var bv = str("\x0a\x01b\x10\x04\x18\x04\x20\x01"); if b != 0 { bv.push(48); bv.push(b as u8); }
        let history = [storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0", "\x0a\x01a\x10\x02\x18\x02\x20\x01\x30\x09" },
              storage_bplus::Entry { "\0\0\0\0\0\0\0\x03_\0\0\0\0\0\0\0\0", av[..] },
              storage_bplus::Entry { "\0\0\0\0\0\0\0\x04_\0\0\0\0\0\0\0\0", bv[..] }];
        storage_bplus::leaf(raw, history);
        var grants: storage_bplus::Entry[>..] = [];
        if (which & 1) != 0 { grants.push(table[0]); } if (which & 2) != 0 { grants.push(table[1]); }
        storage_bplus::leaf(raw, grants); let digest = storage_bplus::snapshot_digest(raw); raw.append(digest);
        var state = storage_bplus::Status { revision: 99, .. }; var rows: storage_bplus::Live[>..] = []; var g: storage_bplus::Grant[>..] = [];
        g.push(storage_bplus::Grant { id: 77, .. }); rows.push(storage_bplus::Live { version: 55, .. });
        let rc = storage_bplus::recover_leases(raw, rows, g, state);
        var want = true;
        for id in [a, b] { if id != 0 && !(id == 1 && (which & 1) != 0) && !(id == 3 && (which & 2) != 0) { want = false; } }
        var post = rc == 4 && state.revision == 99 && g.len == 1 && g[0].id == 77 && rows.len == 1 && rows[0].version == 55;
        if want {
            post = state.revision == 4 && rows.len == 2 && rows[0].lease == a && rows[1].lease == b && g.len == grants.len;
            for item in g {
                var count = 0; if item.id == a { count += 1; } if item.id == b { count += 1; }
                post = post && item.attached == count && item.remaining == (if item.id == 3 { 2 } else { 0 });
            }
        }
        law(index, want, rc == 0, post); index += 1;
    } } }
}
fn offline_cases() {
    var idx = 3185;
    let buckets = [storage_bplus::Entry { "key", "\x04\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" },
                   storage_bplus::Entry { "meta", "\x05\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0" }];
    let entries = [
        storage_bplus::Entry { "\0\0\0\0\0\0\0\x02_\0\0\0\0\0\0\0\0", "\x0a\x01a\x10\x02\x18\x02\x20\x01" },
        storage_bplus::Entry { "\0\0\0\0\0\0\0\x03_\0\0\0\0\0\0\0\0", "\x0a\x02ab\x10\x03\x18\x03\x20\x01" },
        storage_bplus::Entry { "\0\0\0\0\0\0\0\x04_\0\0\0\0\0\0\0\0t", "\x0a\x01a" },
    ];
    let keys = ["a", "ab", "z"];
    for issue in 8 {
        var raw = str("");
        for i in 2 { storage_bplus::allocate(raw, i, 4, 0, 4096); storage_bplus::meta(raw[i * 4096..], i, 6); }
        storage_bplus::allocate(raw, 2, 16, 0, 4096); storage_bplus::leaf(raw, buckets);
        for j in 2 { raw[3 * 4096 + 16 + j * 16] = 1; }
        storage_bplus::leaf(raw, entries);
        let index = if issue == 3 { "\0\0\0\0\0\0\0\0" } else if issue == 4 { "x" } else { "\0\0\0\0\0\0\0\x09" };
        let field = if issue == 2 { "scheduledCompactRev" } else { "finishedCompactRev" };
        let rev = if issue == 5 { "bad" } else { "\0\0\0\0\0\0\0\x03_\0\0\0\0\0\0\0\0" };
        let meta = [storage_bplus::Entry { "consistent_index", index }, storage_bplus::Entry { field, rev }];
        storage_bplus::leaf(raw, meta[..(if issue == 0 { 1 } else { 2 })]);
        storage_bplus::allocate(raw, 6, 0, 0, 4096);
        if issue == 6 { raw[72] ^= 1; }
        if issue == 7 { raw.push(1); }
        for at in 6 { for prefix in 2 { for key in 3 {
            var rows: storage_bplus::Live[>..] = []; rows.push(storage_bplus::Live { version: 77, .. });
            var info = storage_bplus::Offline { current: 88, .. };
            let rc = storage_bplus::offline_range(raw, keys[key], prefix == 1, at, rows, info);
            let now = if at == 0 { 4 } else { at };
            let has_a = key == 0 && (now == 2 || now == 3);
            let has_ab = (key == 1 || (key == 0 && prefix == 1)) && now >= 3;
            var count = 0; if has_a { count += 1; } if has_ab { count += 1; }
            var want = 0;
            if issue >= 3 { want = 4; } else if at == 5 { want = 7; }
            else if issue > 0 && now < 3 { want = 8; }
            else if prefix == 0 && count == 0 { want = 5; }
            var post = rows.len == 1 && rows[0].version == 77 && info.current == 88;
            if want == 0 {
                post = info.current == 4 && info.bytes == 24576 && info.consistent == 9 && rows.len == count;
                if has_a { post = post && raw[rows[0].key..rows[0].stop] == "a"; }
                if has_ab { post = post && raw[rows[count - 1].key..rows[count - 1].stop] == "ab"; }
            }
            law(idx, want == 0, rc == 0, post && rc == want); idx += 1;
        } } }
    }
}
