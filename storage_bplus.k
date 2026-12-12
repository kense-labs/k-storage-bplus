namespace storage_bplus;
import std;
import os;
import .internal.bplus_sha;
struct Entry { key: const u8[:], value: const u8[:], }
struct Split { left: i64 = 0, separator: u8[..128] = "", }
fn bplus_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; } if rc == 1 { return "invalid node size"; } if rc == 2 { return "invalid record"; } if rc == 3 { return "unordered keys"; } if rc == 4 { return "invalid snapshot"; } if rc == 5 { return "not found"; } return "file error";
}
fn order(a: const u8[:], b: const u8[:]) -> i64 {
    for i in min(a.len, b.len) { if a[i] != b[i] { return if a[i] < b[i] { -1 } else { 1 }; } } return a.len - b.len;
}
fn validate(rows: const Entry[:]) -> i64 {
    for i in rows.len {
        let r = rows[i]; if r.key.len == 0 || r.key.len > 128 || r.value.len > 16384 { return 2; }
        if i > 0 && order(rows[i - 1].key, r.key) >= 0 { return 3; }
    } return 0;
}
// Choose the smallest pivot minimizing the larger leaf. Both leaves need two keys.
fn split_node(rows: const Entry[:], out: Split&) -> i64 {
    if rows.len < 4 || rows.len > 128 { return 1; } let rc = validate(rows); if rc != 0 { return rc; }
    var total = 0; for r in rows { total += 16 + r.key.len + r.value.len; }
    var left = 0; var best = total + 1; var pivot = 0;
    for i in rows.len - 2 { let r = rows[i]; left += 16 + r.key.len + r.value.len;
        let cost = max(left, total - left); if i >= 1 && cost < best { best = cost; pivot = i + 1; } }
    out = Split { pivot, rows[pivot].key }; return 0;
}
fn put(dst: u8[:], at: i64, n: i64, x: i64) { for i in n { dst[at + i] = (x >> (8 * i)) as! u8; } }
fn get(src: const u8[:], at: i64, n: i64) -> i64 { var x: i64 = 0; for i in n { x |= (src[at + i] as i64) << (8 * i); } return x; }
fn copy_at(dst: u8[:], at: i64, src: const u8[:]) { for i in src.len { dst[at + i] = src[i]; } }
fn meta(page: u8[:], id: i64, count: i64) {
    put(page, 0, 8, id); page[8] = 4; put(page, 16, 4, 0xed0cdaed); page[20] = 2; put(page, 24, 4, 4096); page[32] = 3; page[48] = 2; put(page, 56, 8, count); page[64] = (id + 2) as u8;
    var h: u64 = 14695981039346656037; for c in page[16..72] { h ^= c; h *= 1099511628211; }
    for i in 8 { page[72 + i] = (h >> (8 * i)) as! u8; }
}
fn allocate(data: u8[>..]&, id: i64, kind: u8, count: i64, size: i64) {
    let pages = (size + 4095) / 4096; let start = data.len; var zero: u8[4096] = [0; 4096]; for j in pages { data.append(zero); }
    put(data, start, 8, id); data[start + 8] = kind; put(data, start + 10, 2, count); put(data, start + 12, 4, pages - 1);
}
fn leaf(data: u8[>..]&, rows: const Entry[:]) {
    let base = data.len; var size = 16; for r in rows { size += 16 + r.key.len + r.value.len; }
    allocate(data, base / 4096, 2, rows.len, size); var at = base + 16 + 16 * rows.len;
    for i in rows.len { let r = rows[i]; let e = base + 16 + 16 * i;
        put(data, e + 4, 4, at - e); put(data, e + 8, 4, r.key.len); put(data, e + 12, 4, r.value.len);
        copy_at(data, at, r.key); at += r.key.len; copy_at(data, at, r.value); at += r.value.len; }
}
// Immutable little-endian bbolt image with one bucket named key.
fn build(rows: const Entry[:], fanout: i64, out: u8[>..]&) -> i64 {
    if rows.len > 128 || fanout < 4 || fanout > 32 { return 1; } let rc = validate(rows); if rc != 0 { return rc; }
    var cuts: i64[>..] = []; cuts.push(0); cuts.push(rows.len); var i = 0;
    while i + 1 < cuts.len {
        let a = cuts[i]; let b = cuts[i + 1]; if b - a <= fanout { i += 1; continue; }
        var split = Split { .. }; if split_node(rows[a..b], split) != 0 { return 1; }
        cuts.push(b); var j = cuts.len - 2; while j > i + 1 { cuts[j] = cuts[j - 1]; j -= 1; } cuts[i + 1] = a + split.left;
    }
    var data = str(""); allocate(data, 0, 4, 0, 4096); allocate(data, 1, 4, 0, 4096); allocate(data, 2, 16, 0, 4096); allocate(data, 3, 2, 1, 4096);
    let root = 3 * 4096; data[root + 16] = 1; data[root + 20] = 16; data[root + 24] = 3; data[root + 28] = 16; copy_at(data, root + 32, "key"); data[root + 35] = 4;
    let groups = cuts.len - 1;
    if groups == 1 { leaf(data, rows); } else {
        let base = data.len; var size = 16 + 16 * groups; for k in groups { size += rows[cuts[k]].key.len; }
        allocate(data, 4, 1, groups, size); var pos = base + 16 + 16 * groups;
        for k in groups { let key = rows[cuts[k]].key; let e = base + 16 + 16 * k;
            put(data, e, 4, pos - e); put(data, e + 4, 4, key.len); put(data, e + 8, 8, data.len / 4096); copy_at(data, pos, key); pos += key.len;
            leaf(data, rows[cuts[k]..cuts[k + 1]]); }
    }
    meta(data[..4096], 0, data.len / 4096); meta(data[4096..8192], 1, data.len / 4096); let digest = bplus_sha::sha256(data); data.append(digest); out.clear(); out.append(data); return 0;
}
fn save(path: const u8[:], rows: const Entry[:], fanout: i64) -> i64 {
    if path.len == 0 || contains(path, 0) { return 6; } var data = str(""); let rc = build(rows, fanout, data); if rc != 0 { return rc; }
    return if write_file_atomic(path, data) { 0 } else { 6 };
}
fn find_value(data: const u8[:], key: const u8[:], out: u8[>..]&) -> i64 {
    if data.len < 20512 || data.len > 3145760 || data.len % 4096 != 32 { return 4; }
    let end = data.len - 32; let hash = bplus_sha::sha256(data[..end]); if hash[..] != data[end..] { return 4; }
    var header: u8[4096] = [0; 4096]; for id in 2 { meta(header, id, end / 4096); if data[id * 4096..id * 4096 + 4096] != header[..] { return 4; } }
    if data[12320..12323] != "key" || get(data, 12323, 8) != 4 { return 4; }
    var page = 4; var found = -1; var len = 0;
    for depth in 2 {
        if page < 4 || page >= end / 4096 { return 4; } let at = page * 4096;
        let kind = get(data, at + 8, 2); let count = get(data, at + 10, 2); let stop = at + 4096 * (1 + get(data, at + 12, 4));
        if get(data, at, 8) != page || stop > end || count > 128 || at + 16 + count * 16 > stop { return 4; }
        let branch = kind == 1; if (branch && (depth != 0 || count < 2)) || (!branch && kind != 2) { return 4; }
        var pos = at + 16 + 16 * count; var previous = str(""); var next = -1;
        for i in count {
            let e = at + 16 + 16 * i; let q = if branch { e } else { e + 4 };
            if !branch && get(data, e, 4) != 0 { return 4; }
            let size = get(data, q + 4, 4); let n = if branch { 0 } else { get(data, e + 12, 4) };
            if e + get(data, q, 4) != pos || size < 1 || size > 128 || n > 16384 || pos + size + n > stop { return 4; }
            let name = data[pos..pos + size]; if order(previous, name) >= 0 { return 4; } previous.clear(); previous.append(name);
            let cmp = order(name, key); if branch {
                let child = get(data, e + 8, 8); if child < stop / 4096 || child >= end / 4096 { return 4; } if cmp <= 0 { next = child; }
            } else if cmp == 0 { found = pos + size; len = n; }
            pos += size + n;
        }
        if !branch { if found < 0 { return 5; } out.append(data[found..found + len]); return 0; }
        if next < 0 { return 5; } page = next;
    } return 4;
}
