import std;
import storage_bplus from "..";
import os;
fn main() {
    var dir = str(""); assert(temp_dir(dir)); let path = str(dir, "/bplus-", random_seed());
    var big = str(""); for i in 9000 { big.push((i % 251) as u8); }
    let names = ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l"]; var rows: storage_bplus::Entry[>..] = [];
    for i in names.len { rows.push(storage_bplus::Entry { names[i], if i == 3 { big[..] } else { names[i] } }); }
    assert(storage_bplus::save(path, rows, 4) == 0); defer delete_file(path); var raw = str(""); assert(read_file(path, raw));
    check_image(raw, rows);
    for i in rows.len { var value = str(""); assert(storage_bplus::find_value(raw, names[i], value) == 0 && value[..] == rows[i].value); }
    var buf = str("keep"); assert(storage_bplus::find_value(raw, "z", buf) == 5 && buf == "keep");
    let old = str(raw); raw[21000] ^= 1; assert(storage_bplus::find_value(raw, "a", buf) == 4 && buf == "keep");
    for i in 16 { let n = (random_seed() % (old.len as u64)) as i64; assert(write_file_atomic(path, old[..n])); var cut = str(""); assert(read_file(path, cut) && storage_bplus::find_value(cut, "d", buf) == 4 && buf == "keep"); }
    assert(write_file_atomic(path, old)); rows[1].key = "a"; assert(storage_bplus::save(path, rows, 4) == 3);
    var replay = str(""); assert(read_file(path, replay) && replay == old && storage_bplus::find_value(replay, "d", buf) == 0 && buf[4..] == big[..]);
    assert(storage_bplus::bplus_diagnostic(4) == "invalid snapshot"); print("E2E OK");
}

fn check_image(raw: const u8[:], rows: const storage_bplus::Entry[:]) {
    var records: storage_bplus::Record[>..] = [];
    var info = storage_bplus::Image { .. };
    assert(storage_bplus::scan_bucket(raw, "key", records, info) == 0 && info.tx == 3 && info.size == 4096 && records.len == rows.len);
    for i in records.len {
        let r = records[i];
        assert(!r.bucket && raw[r.key..r.value] == rows[i].key && raw[r.value..r.end] == rows[i].value);
    }
    assert(storage_bplus::scan_bucket(raw, "other", records, info) == 5);
    var invalid = str(raw); invalid[invalid.len - 1] ^= 1;
    assert(storage_bplus::scan_bucket(invalid, "key", records, info) == 4);
    let base = 4 * 4096;
    let n = storage_bplus::get(raw, base + 10, 2);
    for i in 9 {
        var bytes = str(raw[..raw.len - 32]);
        if i == 0 { bytes[72] ^= 1; }
        if i == 1 { bytes[4096 + 72] ^= 1; }
        if i == 2 { bytes[base + 24] = 4; }
        if i == 3 { bytes[base + 40] = bytes[base + 24]; }
        if i == 4 { bytes[base + 16 + n * 16] ^= 1; }
        if i == 5 { bytes[base + 12] = 250; }
        if i == 6 { bytes[5 * 4096 + 20] ^= 1; }
        if i == 7 { bytes[base + 24] = 3; }
        if i == 8 { bytes[3 * 4096 + 35] = 2; }
        assert(storage_bplus::scan_pages(bytes, "key", records, info) == 4 && records.len == rows.len && info.tx == 3 && raw[records[0].key..records[0].value] == "a");
    }
}
