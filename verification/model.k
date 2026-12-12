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
}
