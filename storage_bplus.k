namespace storage_bplus;
import std;
import os;
import .internal.bplus_sha;
const ZERO_PAGE: u8[4096] = [0; 4096];
const CRC32C_LUT: u32[256] = [
    0x00000000, 0xf26b8303, 0xe13b70f7, 0x1350f3f4, 0xc79a971f, 0x35f1141c, 0x26a1e7e8, 0xd4ca64eb,
    0x8ad958cf, 0x78b2dbcc, 0x6be22838, 0x9989ab3b, 0x4d43cfd0, 0xbf284cd3, 0xac78bf27, 0x5e133c24,
    0x105ec76f, 0xe235446c, 0xf165b798, 0x030e349b, 0xd7c45070, 0x25afd373, 0x36ff2087, 0xc494a384,
    0x9a879fa0, 0x68ec1ca3, 0x7bbcef57, 0x89d76c54, 0x5d1d08bf, 0xaf768bbc, 0xbc267848, 0x4e4dfb4b,
    0x20bd8ede, 0xd2d60ddd, 0xc186fe29, 0x33ed7d2a, 0xe72719c1, 0x154c9ac2, 0x061c6936, 0xf477ea35,
    0xaa64d611, 0x580f5512, 0x4b5fa6e6, 0xb93425e5, 0x6dfe410e, 0x9f95c20d, 0x8cc531f9, 0x7eaeb2fa,
    0x30e349b1, 0xc288cab2, 0xd1d83946, 0x23b3ba45, 0xf779deae, 0x05125dad, 0x1642ae59, 0xe4292d5a,
    0xba3a117e, 0x4851927d, 0x5b016189, 0xa96ae28a, 0x7da08661, 0x8fcb0562, 0x9c9bf696, 0x6ef07595,
    0x417b1dbc, 0xb3109ebf, 0xa0406d4b, 0x522bee48, 0x86e18aa3, 0x748a09a0, 0x67dafa54, 0x95b17957,
    0xcba24573, 0x39c9c670, 0x2a993584, 0xd8f2b687, 0x0c38d26c, 0xfe53516f, 0xed03a29b, 0x1f682198,
    0x5125dad3, 0xa34e59d0, 0xb01eaa24, 0x42752927, 0x96bf4dcc, 0x64d4cecf, 0x77843d3b, 0x85efbe38,
    0xdbfc821c, 0x2997011f, 0x3ac7f2eb, 0xc8ac71e8, 0x1c661503, 0xee0d9600, 0xfd5d65f4, 0x0f36e6f7,
    0x61c69362, 0x93ad1061, 0x80fde395, 0x72966096, 0xa65c047d, 0x5437877e, 0x4767748a, 0xb50cf789,
    0xeb1fcbad, 0x197448ae, 0x0a24bb5a, 0xf84f3859, 0x2c855cb2, 0xdeeedfb1, 0xcdbe2c45, 0x3fd5af46,
    0x7198540d, 0x83f3d70e, 0x90a324fa, 0x62c8a7f9, 0xb602c312, 0x44694011, 0x5739b3e5, 0xa55230e6,
    0xfb410cc2, 0x092a8fc1, 0x1a7a7c35, 0xe811ff36, 0x3cdb9bdd, 0xceb018de, 0xdde0eb2a, 0x2f8b6829,
    0x82f63b78, 0x709db87b, 0x63cd4b8f, 0x91a6c88c, 0x456cac67, 0xb7072f64, 0xa457dc90, 0x563c5f93,
    0x082f63b7, 0xfa44e0b4, 0xe9141340, 0x1b7f9043, 0xcfb5f4a8, 0x3dde77ab, 0x2e8e845f, 0xdce5075c,
    0x92a8fc17, 0x60c37f14, 0x73938ce0, 0x81f80fe3, 0x55326b08, 0xa759e80b, 0xb4091bff, 0x466298fc,
    0x1871a4d8, 0xea1a27db, 0xf94ad42f, 0x0b21572c, 0xdfeb33c7, 0x2d80b0c4, 0x3ed04330, 0xccbbc033,
    0xa24bb5a6, 0x502036a5, 0x4370c551, 0xb11b4652, 0x65d122b9, 0x97baa1ba, 0x84ea524e, 0x7681d14d,
    0x2892ed69, 0xdaf96e6a, 0xc9a99d9e, 0x3bc21e9d, 0xef087a76, 0x1d63f975, 0x0e330a81, 0xfc588982,
    0xb21572c9, 0x407ef1ca, 0x532e023e, 0xa145813d, 0x758fe5d6, 0x87e466d5, 0x94b49521, 0x66df1622,
    0x38cc2a06, 0xcaa7a905, 0xd9f75af1, 0x2b9cd9f2, 0xff56bd19, 0x0d3d3e1a, 0x1e6dcdee, 0xec064eed,
    0xc38d26c4, 0x31e6a5c7, 0x22b65633, 0xd0ddd530, 0x0417b1db, 0xf67c32d8, 0xe52cc12c, 0x1747422f,
    0x49547e0b, 0xbb3ffd08, 0xa86f0efc, 0x5a048dff, 0x8ecee914, 0x7ca56a17, 0x6ff599e3, 0x9d9e1ae0,
    0xd3d3e1ab, 0x21b862a8, 0x32e8915c, 0xc083125f, 0x144976b4, 0xe622f5b7, 0xf5720643, 0x07198540,
    0x590ab964, 0xab613a67, 0xb831c993, 0x4a5a4a90, 0x9e902e7b, 0x6cfbad78, 0x7fab5e8c, 0x8dc0dd8f,
    0xe330a81a, 0x115b2b19, 0x020bd8ed, 0xf0605bee, 0x24aa3f05, 0xd6c1bc06, 0xc5914ff2, 0x37faccf1,
    0x69e9f0d5, 0x9b8273d6, 0x88d28022, 0x7ab90321, 0xae7367ca, 0x5c18e4c9, 0x4f48173d, 0xbd23943e,
    0xf36e6f75, 0x0105ec76, 0x12551f82, 0xe03e9c81, 0x34f4f86a, 0xc69f7b69, 0xd5cf889d, 0x27a40b9e,
    0x79b737ba, 0x8bdcb4b9, 0x988c474d, 0x6ae7c44e, 0xbe2da0a5, 0x4c4623a6, 0x5f16d052, 0xad7d5351,
];
struct Entry { key: const u8[:], value: const u8[:], }
struct Split { left: i64 = 0, separator: u8[..128] = "", }
inline fn bplus_diagnostic(rc: i64) -> const u8[:] {
    if rc == 0 { return "ok"; } if rc == 1 { return "invalid node size"; } if rc == 2 { return "invalid record"; } if rc == 3 { return "unordered keys"; } if rc == 4 { return "invalid snapshot"; } if rc == 5 { return "not found"; } if rc == 7 { return "future revision"; } if rc == 8 { return "compacted revision"; } return "file error";
}
inline fn order(a: const u8[:], b: const u8[:]) -> i64 { return compare(a, b); }
inline fn validate(rows: const Entry[:]) -> i64 {
    for i in rows.len {
        let r = rows[i]; if r.key.len == 0 || r.key.len > 128 || r.value.len > 16384 { return 2; }
        if i > 0 && order(rows[i - 1].key, r.key) >= 0 { return 3; }
    } return 0;
}
// Choose the smallest pivot minimizing the larger leaf. Both leaves need two keys.
inline fn split_node(rows: const Entry[:], out: Split&) -> i64 {
    if rows.len < 4 || rows.len > 128 { return 1; } let rc = validate(rows); if rc != 0 { return rc; }
    var total = 0; for r in rows { total += 16 + r.key.len + r.value.len; }
    var left = 0; var best = total + 1; var pivot = 0;
    for i in rows.len - 2 { let r = rows[i]; left += 16 + r.key.len + r.value.len;
        let cost = max(left, total - left); if i >= 1 && cost < best { best = cost; pivot = i + 1; } }
    out = Split { pivot, rows[pivot].key }; return 0;
}
inline fn put(dst: u8[:], at: i64, n: i64, x: i64) { let d = dst[at..at + n]; for i in n { d[i] = (x >> (8 * i)) as! u8; } }
inline fn get(src: const u8[:], at: i64, n: i64) -> i64 { let s = src[at..at + n]; var x: i64 = 0; for i in n { x |= (s[i] as i64) << (8 * i); } return x; }
inline fn copy_at(dst: u8[:], at: i64, src: const u8[:]) { let d = dst[at..at + src.len]; for i in src.len { d[i] = src[i]; } }
inline fn meta(page: u8[:], id: i64, count: i64) {
    put(page, 0, 8, id); page[8] = 4; put(page, 16, 4, 0xed0cdaed); page[20] = 2; put(page, 24, 4, 4096); page[32] = 3; page[48] = 2; put(page, 56, 8, count); page[64] = (id + 2) as u8;
    var h: u64 = 14695981039346656037; for c in page[16..72] { h ^= c; h *= 1099511628211; }
    for i in 8 { page[72 + i] = (h >> (8 * i)) as! u8; }
}
inline fn allocate(data: u8[>..]&, id: i64, kind: u8, count: i64, size: i64) {
    let pages = (size + 4095) >> 12; let start = data.len; for j in pages { data.append(ZERO_PAGE); }
    put(data, start, 8, id); data[start + 8] = kind; put(data, start + 10, 2, count); put(data, start + 12, 4, pages - 1);
}
fn leaf(data: u8[>..]&, rows: const Entry[:]) {
    let base = data.len; var size = 16; for r in rows { size += 16 + r.key.len + r.value.len; }
    allocate(data, base >> 12, 2, rows.len, size); var at = base + 16 + 16 * rows.len;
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
        cuts.push(b); var j = cuts.len - 1; while j > i + 1 { cuts[j] = cuts[j - 1]; j -= 1; } cuts[i + 1] = a + split.left;
    }
    var data = str(""); allocate(data, 0, 4, 0, 4096); allocate(data, 1, 4, 0, 4096); allocate(data, 2, 16, 0, 4096); allocate(data, 3, 2, 1, 4096);
    let root = 3 * 4096; data[root + 16] = 1; data[root + 20] = 16; data[root + 24] = 3; data[root + 28] = 16; copy_at(data, root + 32, "key"); data[root + 35] = 4;
    let groups = cuts.len - 1;
    if groups == 1 { leaf(data, rows); } else {
        let base = data.len; var size = 16 + 16 * groups; for k in groups { size += rows[cuts[k]].key.len; }
        allocate(data, 4, 1, groups, size); var pos = base + 16 + 16 * groups;
        for k in groups { let key = rows[cuts[k]].key; let e = base + 16 + 16 * k;
            put(data, e, 4, pos - e); put(data, e + 4, 4, key.len); put(data, e + 8, 8, data.len >> 12); copy_at(data, pos, key); pos += key.len;
            leaf(data, rows[cuts[k]..cuts[k + 1]]); }
    }
    meta(data[..4096], 0, data.len >> 12); meta(data[4096..8192], 1, data.len >> 12); let digest = snapshot_digest(data); data.append(digest); out.clear(); out.append(data); return 0;
}
fn save(path: const u8[:], rows: const Entry[:], fanout: i64) -> i64 {
    if path.len == 0 || contains(path, 0) { return 6; } var data = str(""); let rc = build(rows, fanout, data); if rc != 0 { return rc; }
    return if write_file_atomic(path, data) { 0 } else { 6 };
}
fn find_value(data: const u8[:], key: const u8[:], out: u8[>..]&) -> i64 {
    if data.len < 20512 || data.len > 3145760 || (data.len & 4095) != 32 { return 4; }
    let end = data.len - 32; let hash = snapshot_digest(data[..end]); if hash[..] != data[end..] { return 4; }
    var header: u8[4096] = [0; 4096]; for id in 2 { meta(header, id, end >> 12); if data[id * 4096..id * 4096 + 4096] != header[..] { return 4; } }
    if data[12320..12323] != "key" || get(data, 12323, 8) != 4 { return 4; }
    var page = 4; var found = -1; var len = 0;
    for depth in 2 {
        if page < 4 || page >= end >> 12 { return 4; } let at = page * 4096;
        let kind = get(data, at + 8, 2); let count = get(data, at + 10, 2); let stop = at + 4096 * (1 + get(data, at + 12, 4));
        if get(data, at, 8) != page || stop > end || count > 128 || at + 16 + count * 16 > stop { return 4; }
        let branch = kind == 1; if branch && depth != 0 { break; } if (branch && count < 2) || (!branch && kind != 2) { return 4; }
        var pos = at + 16 + 16 * count; var prev_s = 0; var prev_e = 0; var next = -1;
        for i in count {
            let e = at + 16 + 16 * i; let q = if branch { e } else { e + 4 };
            if !branch && get(data, e, 4) != 0 { return 4; }
            let size = get(data, q + 4, 4); let n = if branch { 0 } else { get(data, e + 12, 4) };
            if e + get(data, q, 4) != pos || size < 1 || size > 128 || n > 16384 || pos + size + n > stop { return 4; }
            let name = data[pos..pos + size]; if i > 0 && order(data[prev_s..prev_e], name) >= 0 { return 4; } prev_s = pos; prev_e = pos + size;
            let cmp = order(name, key); if branch {
                let child = get(data, e + 8, 8); if child < stop >> 12 || child >= end >> 12 { return 4; } if cmp <= 0 { next = child; }
            } else if cmp == 0 { found = pos + size; len = n; }
            pos += size + n;
        }
        if !branch { if found < 0 { return 5; } out.append(data[found..found + len]); return 0; }
        if next < 0 { return 5; } page = next;
    } return 4;
}

// Offsets refer to the supplied immutable snapshot. The directory is traversed
// first, then only the selected bucket. Nested bucket values stay opaque.
struct Record { key: i64, value: i64, end: i64, bucket: bool }
struct Image { size: i64 = 0, pages: i64 = 0, root: i64 = 0, tx: i64 = 0, freelist: i64 = 0 }
inline fn read_meta(data: const u8[:], size: i64, id: i64, out: Image&) -> bool {
    if size < 1024 || size > 65536 || (size & (size - 1)) != 0 || id < 0 || id > 1 || data.len < 4 * size || data.len % size != 0 { return false; }
    let page = data[id * size..id * size + 80];
    if get(page, 0, 8) != id || get(page, 8, 8) != 4 || get(page, 16, 4) != 0xed0cdaed || get(page, 20, 4) != 2 || get(page, 24, 4) != size || get(page, 28, 4) != 0 { return false; }
    var sum: u64 = 14695981039346656037;
    for c in page[16..72] { sum ^= c; sum *= 1099511628211; }
    for i in 8 { if page[72 + i] != (sum >> (8 * i)) as! u8 { return false; } }
    let top = get(page, 56, 8); let root = get(page, 32, 8); let free = get(page, 48, 8); let tx = get(page, 64, 8);
    if top < 4 || top > data.len / size || root < 2 || root >= top || tx < 0 || root == free { return false; }
    if free != -1 && (free < 2 || free >= top) { return false; }
    out = Image { size, top, root, tx, free }; return true;
}
inline fn snapshot_meta(data: const u8[:], out: Image&) -> bool {
    if data.len < 4096 || data.len > 67108864 { return false; }
    let size = get(data, 24, 4);
    var a = Image { .. }; var b = Image { .. };
    if !read_meta(data, size, 0, a) || !read_meta(data, size, 1, b) { return false; }
    // Tx.WriteTo exports the current transaction in slot zero even for odd IDs.
    if a.tx - b.tx != 1 && b.tx - a.tx != 1 { return false; }
    let chosen = if a.tx > b.tx { a } else { b };
    if chosen.pages * size != data.len { return false; }
    out = chosen; return true;
}
recursive fn walk(data: const u8[:], meta: const Image&, page: i64, inline_start: i64, inline_end: i64, depth: i64, used: u8[:], rows: Record[>..]&) -> bool {
    if meta.size < 1024 || meta.pages != data.len / meta.size || meta.pages > used.len || depth < 0 { return false; }
    if depth >= 16 || page < 0 || page >= meta.pages || page == 1 { return false; }
    var base = inline_start; var stop = inline_end;
    if page == 0 {
        if depth != 0 || base < 0 || stop > data.len || stop - base < 16 || get(data, base + 12, 4) != 0 { return false; }
    } else {
        base = page * meta.size;
        let blocks = 1 + get(data, base + 12, 4);
        if blocks > meta.pages - page { return false; }
        for j in page..page + blocks { if used[j] != 0 { return false; } used[j] = 1; }
        stop = base + blocks * meta.size;
    }
    let kind = get(data, base + 8, 2);
    let count = get(data, base + 10, 2);
    let branch = kind == 1;
    if get(data, base, 8) != page || (!branch && kind != 2) || (branch && (count < 2 || page == 0)) || (depth > 0 && count == 0) { return false; }
    var pos = base + 16 + count * 16;
    if pos > stop { return false; }
    for i in count {
        let el = base + 16 + i * 16; let at = if branch { el } else { el + 4 };
        let flags = if branch { 0 } else { get(data, el, 4) };
        let k = get(data, at + 4, 4); let len = if branch { 0 } else { get(data, el + 12, 4) };
        if flags > 1 || (flags == 1 && len < 16) || pos != el + get(data, at, 4) || k < 1 || k > 32768 || k + len > stop - pos { return false; }
        let key = data[pos..pos + k];
        if rows.len > 0 {
            let prior = rows[rows.len - 1];
            if order(data[prior.key..prior.value], key) >= 0 { return false; }
        }
        if branch {
            let child = get(data, el + 8, 8); let start = rows.len;
            if child < 2 || !walk(data, meta, child, 0, 0, depth + 1, used, rows) || rows.len == start { return false; }
            let first = rows[start];
            if key != data[first.key..first.value] { return false; }
        } else {
            if rows.len >= 262144 { return false; }
            rows.push(Record { pos, pos + k, pos + k + len, flags == 1 });
        }
        pos += k + len;
    }
    return true;
}
fn scan_bucket(data: const u8[:], name: const u8[:], out: Record[>..]&, info: Image&) -> i64 {
    if name.len < 1 || name.len > 32768 { return 2; }
    if data.len < 4128 || data.len > 67108896 { return 4; }
    let end = data.len - 32;
    let digest = snapshot_digest(data[..end]);
    if digest[..] != data[end..] { return 4; }
    return scan_pages(data[..end], name, out, info);
}
// Standalone, unpadded transaction image without the transport digest.
fn scan_pages(data: const u8[:], name: const u8[:], out: Record[>..]&, info: Image&) -> i64 {
    if name.len < 1 || name.len > 32768 { return 2; }
    let end = data.len;
    var meta = Image { .. };
    if !snapshot_meta(data, meta) { return 4; }
    var used = str("");
    for i in meta.pages { used.push(0); }
    if meta.freelist >= 2 { used[meta.freelist] = 1; }
    var dirs: Record[>..] = []; var rows: Record[>..] = [];
    if !walk(data[..end], meta, meta.root, 0, 0, 0, used, dirs) { return 4; }
    var found = false;
    for r in dirs {
        if !r.bucket { return 4; }
        if data[r.key..r.value] != name { continue; }
        let page = get(data, r.value, 8);
        if page != 0 && r.end - r.value != 16 { return 4; }
        if !walk(data[..end], meta, page, r.value + 16, r.end, 0, used, rows) { return 4; }
        found = true;
    }
    if !found { return 5; }
    out.clear(); out.append(rows); info = meta; return 0;
}

// Offsets refer to the sealed input. Only the latest non-deleted revision survives.
struct Live { key: i64 = 0, stop: i64 = 0, value: i64 = 0, end: i64 = 0, created: i64 = 0, modified: i64 = 0, version: i64 = 0, lease: i64 = 0 }
struct Status { checksum: u32 = 0, revision: i64 = 0, count: i64 = 0, bytes: i64 = 0, version: u8[..64] = "" }
fn mark_free(data: const u8[:], m: const Image&, used: u8[:]) -> bool {
    if m.freelist < 2 || m.freelist >= m.pages || m.size < 1024 || m.pages != data.len / m.size || used.len != m.pages { return false; }
    let start = m.freelist * m.size;
    if get(data, start, 8) != m.freelist || get(data, start + 8, 2) != 16 { return false; }
    let blocks = 1 + get(data, start + 12, 4);
    if blocks > m.pages - m.freelist { return false; }
    for i in blocks { used[m.freelist + i] = 1; }
    var n = get(data, start + 10, 2);
    var pos = start + 16;
    if n == 65535 { n = get(data, pos, 8); pos += 8; if n < 65535 { return false; } }
    if n > m.pages - 2 || n > (start + blocks * m.size - pos) / 8 { return false; }
    var prior = 1;
    for i in n {
        let page = get(data, pos + i * 8, 8);
        if page <= prior || page >= m.pages || used[page] != 0 { return false; }
        used[page] = 1; prior = page;
    }
    return true;
}
inline fn crc_step(state: u32, data: const u8[:]) -> u32 {
    var h = state;
    for c in data { h = (h >> 8) ^ CRC32C_LUT[((h ^ (c as u32)) & 255) as i64]; }
    return h;
}
inline fn unsigned_field(data: const u8[:], pos: i64&, stop: i64) -> i64 {
    var x: i64 = 0;
    for j in 9 {
        if pos < 0 || pos >= stop || stop > data.len { return -1; }
        let b = data[pos]; pos += 1; x |= ((b & 127) as i64) << (7 * j);
        if b < 128 { return x; }
    }
    return -1;
}
inline fn unpack_revision(data: const u8[:], r: Record, item: Live&) -> bool {
    let n = r.value - r.key;
    if r.key < 0 || r.end > data.len || r.value >= r.end || (n != 17 && n != 18) || data[r.key + 8] != 95 || data[r.key] >= 128 || data[r.key + 9] >= 128 { return false; }
    let dead = n == 18;
    if dead && data[r.value - 1] != 116 { return false; }
    var main_id: i64 = 0;
    for i in 8 { main_id = (main_id << 8) | data[r.key + i]; }
    if main_id < 1 { return false; }
    var row = Live { modified: main_id, .. };
    var pos = r.value; var mask = 0;
    while pos < r.end {
        let tag = unsigned_field(data, pos, r.end);
        if tag != 10 && tag != 16 && tag != 24 && tag != 32 && tag != 42 && tag != 48 { return false; }
        let bit = 1 << (tag >> 3);
        if (mask & bit) != 0 { return false; } mask |= bit;
        let x = unsigned_field(data, pos, r.end); if x < 0 { return false; }
        if tag == 10 || tag == 42 {
            if x > r.end - pos { return false; }
            if tag == 10 { row.key = pos; row.stop = pos + x; } else { row.value = pos; row.end = pos + x; }
            pos += x;
        } else if tag == 16 { row.created = x; } else if tag == 24 { if x != main_id { return false; } }
        else if tag == 32 { row.version = x; } else { row.lease = x; }
    }
    if row.stop <= row.key { return false; }
    if dead { if mask != 2 { return false; } }
    else if (mask & 30) != 30 || row.created < 1 || row.created > main_id || row.version < 1 { return false; }
    item = row; return true;
}
// Stable order preserves the last subrevision of a key, including tombstones.
fn latest(data: const u8[:], history: Live[>..]&, out: Live[>..]&) {
    var tmp: Live[>..] = [];
    var width = 1;
    while width < history.len {
        tmp.clear();
        var start = 0;
        while start < history.len {
            let mid = min(start + width, history.len); let end = min(mid + width, history.len);
            var a = start; var b = mid;
            while a < mid || b < end {
                var left = b == end;
                if a < mid && b < end {
                    let x = history[a]; let y = history[b];
                    left = order(data[x.key..x.stop], data[y.key..y.stop]) <= 0;
                }
                if left { tmp.push(history[a]); a += 1; } else { tmp.push(history[b]); b += 1; }
            }
            start = end;
        }
        history.clear(); history.append(tmp); width <<= 1;
    }
    out.clear();
    for i in history.len {
        let x = history[i];
        if x.version == 0 { continue; }
        if i + 1 < history.len { let y = history[i + 1]; if (x.stop - x.key) == (y.stop - y.key) && data[x.key..x.stop] == data[y.key..y.stop] { continue; } }
        out.push(x);
    }
}
fn recover_etcd(sealed: const u8[:], out: Live[>..]&, status: Status&) -> i64 {
    if sealed.len < 4128 || sealed.len > 67108896 { return 4; }
    let data = sealed[..sealed.len - 32];
    let digest = snapshot_digest(data); if digest[..] != sealed[data.len..] { return 4; }
    var m = Image { .. };
    if !snapshot_meta(data, m) { return 4; }
    var used = str(""); for i in m.pages { used.push(0); }
    if m.freelist != -1 && !mark_free(data, m, used) { return 4; }
    var dirs: Record[>..] = [];
    if !walk(data, m, m.root, 0, 0, 0, used, dirs) { return 4; }

    var h: u32 = 0xffffffff;
    var report = Status { bytes: data.len, .. };
    var found = false; var history: Live[>..] = []; var rows: Record[>..] = [];
    for d in dirs {
        if !d.bucket { return 4; }
        let name = data[d.key..d.value]; h = crc_step(h, name);
        let page = get(data, d.value, 8);
        if page != 0 && d.end - d.value != 16 { return 4; }
        rows.clear();
        if !walk(data, m, page, d.value + 16, d.end, 0, used, rows) { return 4; }
        if name == "key" { found = true; }
        for r in rows {
            if r.bucket { return 4; }
            h = crc_step(h, data[r.key..r.end]);
            if name == "meta" && data[r.key..r.value] == "storageVersion" {
                if r.end - r.value > 64 { return 4; } report.version.append(data[r.value..r.end]);
            }
            if name == "key" {
                var item = Live { .. }; if !unpack_revision(data, r, item) { return 4; }
                report.revision = item.modified; history.push(item);
            }
        }
    }
    if !found { return 5; }
    if m.freelist != -1 { for i in 2..m.pages { if used[i] == 0 { return 4; } } }
    latest(data, history, out);
    report.count = out.len; report.checksum = h ^ 0xffffffff; status = report; return 0;
}
inline fn snapshot_digest(data: const u8[:]) -> u8[32] { return bplus_sha::sha256(data); }

// Keep the original single voter and the complete MVCC history. A different
// cluster configuration requires constructing new membership buckets.
fn prepare_single(sealed: const u8[:], hex: const u8[:], member: const u8[:], out: u8[>..]&, status: Status&) -> i64 {
    if hex.len < 1 || hex.len > 16 || member.len < 10 || member.len > 256 { return 2; }
    var id: u64 = 0;
    for c in hex {
        if c >= 48 && c <= 57 { id = (id << 4) | (c - 48); } else if c >= 97 && c <= 102 { id = (id << 4) | (c - 87); } else { return 2; }
    }
    let prefix = str("{\"id\":", id, ",\"peerURLs\":[\"");
    if id == 0 || hex[0] == 48 || member.len <= prefix.len || member[..prefix.len] != prefix[..] || member[member.len - 1] != 125 { return 2; }
    var live:   Live[>..]  = []; var state = Status { .. };
    var grants: Grant[>..] = []; let code = recover_leases(sealed, live, grants, state); if code != 0 { return code; }
    let data = sealed[..state.bytes];
    var rows: Record[>..] = []; var info = Image { .. };
    if scan_pages(data, "members_removed", rows, info) != 0 || rows.len != 0 { return 4; }
    if scan_pages(data, "members", rows, info) != 0 || rows.len != 1 { return 4; }
    let only = rows[0];
    if data[only.key..only.value] != hex || only.end - only.value < member.len { return 4; }
    let old = data[only.value..only.end];
    if old != member {
        let head = str(member[..member.len - 1], ",\"clientURLs\":[");
        if old.len < head.len + 2 || old[..head.len] != head[..] || old[old.len - 2..] != "]}" { return 4; }
    }
    if scan_pages(data, "meta", rows, info) != 0 { return 4; }
    var ci = 0; var term = 0; var voters = false;
    for r in rows {
        let key = data[r.key..r.value];
        if key == "confState" { voters = data[r.value..r.end] == str("{\"voters\":[", id, "],\"auto_leave\":false}"); }
        if key == "consistent_index" || key == "term" {
            if r.end - r.value != 8 { return 4; }
            if key == "term" { term = r.value; } else { ci = r.value; }
        }
    }
    if !voters || ci == 0 || term == 0 { return 4; }
    var db = str(data);
    // A one-entry leaf stores its sole descriptor immediately before the key.
    put(db, only.key - 4, 4, member.len); copy_at(db, only.value, member);
    for i in only.value + member.len..only.end { db[i] = 0; }
    for start in [ci, term] { for j in 7 { db[start + j] = 0; } db[start + 7] = 1; }
    out.clear(); out.append(db); status = state; return 0;
}

// Compact a flat bucket into 4 KiB leaves, with one branch for large buckets.
fn compact_bucket(db: u8[>..]&, items: const Entry[:]) -> bool {
    if items.len > 262144 || (db.len & 4095) != 0 { return false; }
    var starts: i64[>..] = []; var used = 16;
    starts.push(0);
    for i in items.len {
        let row = items[i];
        if row.key.len < 1 || row.key.len > 32768 || row.value.len > 67108864 { return false; }
        if i > 0 && order(items[i - 1].key, row.key) >= 0 { return false; }
        let size = 16 + row.key.len + row.value.len;
        if used + size > 4096 && i > starts[starts.len - 1] && (i - starts[starts.len - 1] >= 2 || used > 4096) {
            starts.push(i); used = 16;
        }
        used += size;
    }
    let groups = starts.len;
    if groups > 65535 { return false; }
    starts.push(items.len);
    let base = db.len; var pos = base + 16 + 16 * groups;
    if groups > 1 {
        var size = pos - base;
        for i in groups { size += items[starts[i]].key.len; }
        if base + size > 67108864 { return false; }
        allocate(db, base >> 12, 1, groups, size);
    }
    for i in groups {
        if groups > 1 {
            let k = items[starts[i]].key; let e = base + 16 + 16 * i;
            put(db, e, 4, pos - e); put(db, e + 4, 4, k.len); put(db, e + 8, 8, db.len >> 12);
            copy_at(db, pos, k); pos += k.len;
        }
        leaf(db, items[starts[i]..starts[i + 1]]);
        if db.len > 67108864 { return false; }
    }
    return true;
}
// Membership entries from storage_wal::plan, in increasing unsigned ID order.
fn prepare_group(sealed: const u8[:], members: const Entry[:], out: u8[>..]&, status: Status&) -> i64 {
    if members.len == 0 || members.len > 5 { return 2; }
    var conf = str("{\"voters\":["); var last: u64 = 0;
    var sorted: Entry[>..] = [];
    for i in members.len {
        let row = members[i]; let hex = row.key;
        if hex.len < 1 || hex.len > 16 || hex[0] == 48 || row.value.len > 256 { return 2; }
        var id: u64 = 0;
        for c in hex {
            if c >= 48 && c <= 57 { id = (id << 4) | (c - 48); } else if c >= 97 && c <= 102 { id = (id << 4) | (c - 87); } else { return 2; }
        }
        let prefix = str("{\"id\":", id, ",\"peerURLs\":[\"");
        if id <= last || row.value.len <= prefix.len || row.value[..prefix.len] != prefix[..] || row.value[row.value.len - 1] != 125 { return 2; }
        if i > 0 { conf.push(44); } conf.append(str(id)); last = id;
        sorted.push(row); var j = i;
        while j > 0 && order(sorted[j - 1].key, row.key) > 0 { sorted[j] = sorted[j - 1]; j -= 1; }
        sorted[j] = row;
    }
    conf.append("],\"auto_leave\":false}");
    var state = Status { .. }; var live: Live[>..] = [];
    var grants: Grant[>..] = []; let rc = recover_leases(sealed, live, grants, state); if rc != 0 { return rc; }
    let data = sealed[..state.bytes]; var m = Image { .. }; if !snapshot_meta(data, m) { return 4; }
    var used = str(""); for j in m.pages { used.push(0); }
    var dirs: Record[>..] = [];
    if !walk(data, m, m.root, 0, 0, 0, used, dirs) || dirs.len > 128 { return 4; }
    var db = str("");
    for i in 2 { allocate(db, i, 4, 0, 4096); }
    allocate(db, 2, 16, 0, 4096);
    var total = 16 + 32 * dirs.len;
    for d in dirs { total += d.value - d.key; }
    allocate(db, 3, 2, dirs.len, total);
    var pos = 3 * 4096 + 16 + dirs.len * 16;
    var ci: u8[8] = [0; 8]; ci[7] = members.len as u8;
    let term = "\0\0\0\0\0\0\0\x01";
    var flags = 0;
    var rows: Record[>..] = [];
    for i in dirs.len {
        let d = dirs[i]; let name = data[d.key..d.value];
        let e = 3 * 4096 + 16 + 16 * i;
        put(db, e, 4, 1); put(db, e + 4, 4, pos - e); put(db, e + 8, 4, name.len); put(db, e + 12, 4, 16);
        copy_at(db, pos, name); pos += name.len; put(db, pos, 8, db.len >> 12);
        copy_at(db, pos + 8, data[d.value + 8..d.value + 16]); pos += 16;
        if name == "members" {
            if !compact_bucket(db, sorted) { return 4; } flags |= 1; continue;
        }
        if name == "members_removed" {
            allocate(db, db.len >> 12, 2, 0, 4096); flags |= 2; continue;
        }
        rows.clear();
        if !walk(data, m, get(data, d.value, 8), d.value + 16, d.end, 0, used, rows) { return 4; }
        var items: Entry[>..] = [];
        for r in rows {
            let k = data[r.key..r.value];
            if name == "meta" {
                if k == "term" || k == "consistent_index" {
                    if r.end - r.value != 8 { return 4; }
                    if k == "term" { items.push(Entry { k, term }); flags |= 4; }
                    else { items.push(Entry { k, ci[..] }); flags |= 8; }
                    continue;
                }
                if k == "confState" { items.push(Entry { k, conf[..] }); flags |= 16; continue; }
            }
            items.push(Entry { k, data[r.value..r.end] });
        }
        if !compact_bucket(db, items) { return 4; }
    }
    if flags != 31 || db.len > 67108864 { return 4; }
    meta(db[..4096], 0, db.len >> 12); meta(db[4096..8192], 1, db.len >> 12);
    out.clear(); out.append(db); status = state; return 0;
}

// RemainingTTL is an optional persisted checkpoint, not a wall-clock deadline.
struct Grant { id: i64 = 0, ttl: i64 = 0, remaining: i64 = 0, attached: i64 = 0 }
inline fn decode_grant(key: const u8[:], payload: const u8[:], out: Grant&) -> bool {
    if key.len != 8 || key[0] >= 128 || payload.len > 30 { return false; }
    var id: i64 = 0; for b in key { id = (id << 8) | b; }
    if id == 0 { return false; }
    var g = Grant { .. }; var pos = 0; var seen = 0;
    while pos < payload.len {
        let tag = unsigned_field(payload, pos, payload.len);
        if tag != 8 && tag != 16 && tag != 24 { return false; }
        let bit = 1 << (tag >> 3); if (seen & bit) != 0 { return false; } seen |= bit;
        let x = unsigned_field(payload, pos, payload.len); if x < 0 { return false; }
        if tag == 8 { g.id = x; } else if tag == 16 { g.ttl = x; } else { g.remaining = x; }
    }
    if g.id != id || g.ttl < 1 || g.ttl > 9000000000 || g.remaining > g.ttl { return false; }
    out = g; return true;
}
fn recover_leases(sealed: const u8[:], out: Live[>..]&, grants: Grant[>..]&, status: Status&) -> i64 {
    var state = Status { .. }; var live: Live[>..] = [];
    let rc = recover_etcd(sealed, live, state); if rc != 0 { return rc; }
    var meta = Image { .. }; var records: Record[>..] = [];
    let scan = scan_pages(sealed[..state.bytes], "lease", records, meta);
    if scan != 0 && scan != 5 { return 4; }
    var table: Grant[>..] = [];
    for r in records {
        var g = Grant { .. };
        if r.bucket || !decode_grant(sealed[r.key..r.value], sealed[r.value..r.end], g) { return 4; }
        table.push(g);
    }
    // Only the latest live value owns an attachment. Earlier revisions can
    // refer to already revoked leases without invalidating the database.
    for item in live {
        if item.lease == 0 { continue; }
        var lo = 0; var hi = table.len;
        while lo < hi {
            let mid = (lo + hi) >> 1;
            if table[mid].id < item.lease { lo = mid + 1; } else { hi = mid; }
        }
        if lo == table.len || table[lo].id != item.lease { return 4; }
        table[lo].attached += 1;
    }
    out.clear(); out.append(live); grants.clear(); grants.append(table); status = state; return 0;
}

// Read a stopped etcd member/snap/db, not a SHA-256 sealed snapshot.
// A bbolt file may contain unused preallocated pages after the high water mark.
struct Offline { consistent: u64 = 0, current: i64 = 1, compact: i64 = 0, bytes: i64 = 0 }
fn offline_range(data: const u8[:], key: const u8[:], prefix: bool, revision: i64, out: Live[>..]&, info: Offline&) -> i64 {
    if revision < 0 || (!prefix && key.len == 0) || key.len > 32768 { return 2; }
    if data.len < 4096 || data.len > 67108864 { return 4; }
    let size = get(data, 24, 4);
    var a = Image { .. }; var b = Image { .. };
    if !read_meta(data, size, 0, a) || !read_meta(data, size, 1, b) { return 4; }
    let top = if a.tx > b.tx { a.pages } else { b.pages };
    let raw = data[..top * size];
    var state = Offline { bytes: raw.len, .. }; var image = Image { .. };
    var metadata: Record[>..] = [];
    if scan_pages(raw, "meta", metadata, image) != 0 { return 4; }
    for item in metadata {
        if item.bucket { return 4; }
        let name = raw[item.key..item.value]; let payload = raw[item.value..item.end];
        if name == "consistent_index" {
            if payload.len != 8 { return 4; }
            for c in payload { state.consistent = (state.consistent << 8) | c; }
        } else if name == "finishedCompactRev" || name == "scheduledCompactRev" {
            if payload.len != 17 || payload[8] != 95 || payload[0] >= 128 { return 4; }
            var at = 0; for c in payload[..8] { at = (at << 8) | c; }
            if at > state.compact { state.compact = at; }
        }
    }
    if state.consistent == 0 { return 4; }
    state.current = max(state.current, state.compact);
    var rows: Record[>..] = [];
    if scan_pages(raw, "key", rows, image) != 0 { return 4; }
    var history: Live[>..] = [];
    let upper = str(key, "\xff");
    for row in rows {
        var item = Live { .. };
        if row.bucket || !unpack_revision(raw, row, item) { return 4; }
        state.current = max(state.current, item.modified);
        if revision > 0 && item.modified > revision { continue; }
        let name = raw[item.key..item.stop];
        if prefix {
            if order(name, key) < 0 || order(name, upper) >= 0 { continue; }
        } else if name != key { continue; }
        history.push(item);
    }
    if revision > state.current { return 7; }
    if revision > 0 && revision < state.compact { return 8; }
    var result: Live[>..] = [];
    latest(raw, history, result);
    if !prefix && result.len == 0 { return 5; }
    out.clear(); out.append(result); info = state; return 0;
}
